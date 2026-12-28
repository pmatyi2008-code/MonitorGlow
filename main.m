#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#import <IOKit/IOKitLib.h>
#import <IOKit/hidsystem/ev_keymap.h>
#import <ServiceManagement/ServiceManagement.h>
#import <dlfcn.h>

typedef CFTypeRef (*Create)(CFAllocatorRef,io_service_t);
typedef IOReturn (*Transfer)(CFTypeRef,uint32_t,uint32_t,void*,uint32_t);
static Create createAV;
static Transfer sendAV,readAV;
static uint8_t checksum(uint8_t *p,int n){
 uint8_t c=0x6e^0x51;
 for(int i=0;i<n;i++) c^=p[i];
 return c;
}
static int decode(uint8_t *r){
 if(r[0]!=0x6e||r[1]!=0x88||r[2]!=2||r[3]||r[4]!=16||r[6]||r[7]!=100||r[8]||r[9]>100)return -1;
 return r[9];
}
static int readLevel(CFTypeRef av){
 for(int i=0;i<4;i++){
  uint8_t p[]={0x82,1,16,0},r[11]={};
  p[3]=checksum(p,3);
  int err=sendAV(av,0x37,0x51,p,4);
  usleep(65000);
  if(!err&&!readAV(av,0x37,i<2?0:0x51,r,11)){
   int value=decode(r);
   if(value>=0)return value;
  }
  usleep(50000);
 }
 return -1;
}
static int connectScreen(CFTypeRef *av){
 if(*av){CFRelease(*av); *av=NULL;}
 if(!createAV||!sendAV||!readAV)return -1;
 io_iterator_t iter;
 if(IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("DCPAVServiceProxy"),&iter))return -1;
 io_service_t s;
 int value=-1;
 while((s=IOIteratorNext(iter))){
  NSString *location=CFBridgingRelease(IORegistryEntryCreateCFProperty(s,CFSTR("Location"),NULL,0));
  if([location isEqual:@"External"])*av=createAV(NULL,s);
  IOObjectRelease(s);
  if(*av){
   value=readLevel(*av);
   if(value>=0)break;
   CFRelease(*av); *av=NULL;
  }
 }
 IOObjectRelease(iter);
 return value;
}
// One step per completed DDC write. Ease in and slow down near the target.
static int nextLevel(int current,int target,int previousStep){
 int gap=target-current;
 if(!gap)return current;
 int direction=gap>0?1:-1;
 int limit=MIN(4,1+abs(gap)/11);
 int speed=MIN(limit,1+MAX(0,direction*previousStep));
 return current+direction*speed;
}
static void testRamp(void){
 for(int start=0;start<=100;start++)for(int target=0;target<=100;target++){
  int v=start,step=0,count=0;
  while(v!=target){
   int next=nextLevel(v,target,step);
   assert(next>=0&&next<=100&&abs(next-target)<abs(v-target));
   step=next-v;
   assert(abs(step)<=4);
   if(abs(start-target)<=5)assert(abs(step)==1);
   v=next;count++;
  }
  assert(count<=40);
 }
 assert(nextLevel(40,70,-4)==41&&nextLevel(70,0,4)==69);
 assert(nextLevel(40,40,4)==40);
 puts("Ramp: 10201 pairs and direction changes OK");
}
static BOOL setLevel(CFTypeRef av,int v){
 uint8_t p[]={0x84,3,16,0,v,0};
 p[5]=checksum(p,5);
 for(int i=0;i<2;i++){
  int err=sendAV(av,0x37,0x51,p,6);
  usleep(55000);
  if(!err)return YES;
 }
 return NO;
}
@interface Controller:NSObject<NSApplicationDelegate,NSMenuDelegate>{
 NSStatusItem *status;
 NSMenuItem *info,*keys,*login,*down,*up;
 NSSlider *slider;
 dispatch_queue_t queue;
 CFTypeRef av;
 CFMachPortRef tap;
 BOOL ready,writing,hot;
 int level,applied,previousStep,generation;
}
-(void)step:(int)delta;
-(BOOL)active;
-(void)enableKeys;
@end
static Controller *app;
static OSStatus arrow(EventHandlerCallRef handler,EventRef event,void *data){
 EventHotKeyID k;
 if(!GetEventParameter(event,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof(k),NULL,&k))
  [app step:k.id==1?5:-5];
 return noErr;
}
static CGEventRef media(CGEventTapProxy proxy,CGEventType type,CGEventRef e,void *ctx){
 if(type==kCGEventTapDisabledByTimeout||type==kCGEventTapDisabledByUserInput){[app enableKeys];return e;}
 if(type!=14||![app active])return e;
 NSEvent *event=[NSEvent eventWithCGEvent:e];
 if(event.subtype!=8)return e;
 int key=event.data1>>16;
 if(key!=NX_KEYTYPE_BRIGHTNESS_UP&&key!=NX_KEYTYPE_BRIGHTNESS_DOWN)return e;
 if(((event.data1>>8)&255)==10)[app step:key==NX_KEYTYPE_BRIGHTNESS_UP?5:-5];
 return NULL;
}
@implementation Controller
-(BOOL)active{return ready;}
-(NSMenuItem*)item:(NSString*)title action:(SEL)a{
 NSMenuItem *x=[[NSMenuItem alloc]initWithTitle:title action:a keyEquivalent:@""];
 x.target=self; x.enabled=a!=NULL;
 [status.menu addItem:x];return x;
}
-(void)refresh{
 slider.enabled=down.enabled=up.enabled=ready;
 slider.integerValue=level;
 status.button.title=ready?[NSString stringWithFormat:@" %d%%",level]:@"";
 info.title=ready?@"External display · DDC/CI":@"Looking for a display…";
 status.button.toolTip=info.title;
}
-(void)scan{
 int token=++generation;
 ready=NO; writing=NO; [self refresh];
 dispatch_async(queue,^{
  int v=connectScreen(&self->av);
  dispatch_async(dispatch_get_main_queue(),^{
   if(token!=self->generation)return;
   self->ready=v>=0; self->applied=self->level=MAX(0,v); self->previousStep=0; [self refresh];
   if(v<0){
    self->info.title=@"No response · Check DDC/CI";
    self->status.button.toolTip=self->info.title;
   }
  });
 });
}
-(void)flush{
 if(writing||!ready||applied==level)return;
 writing=YES;
 int v=nextLevel(applied,level,previousStep),token=generation;
 dispatch_async(queue,^{
  BOOL ok=setLevel(self->av,v);
  dispatch_async(dispatch_get_main_queue(),^{
   if(token!=self->generation)return;
   self->writing=NO;
   if(!ok){[self scan];return;}
   self->previousStep=self->level==v?0:v-self->applied;
   self->applied=v;
   [self flush];
  });
 });
}
-(void)step:(int)d{
 if(!ready)return;
 level=MAX(0,MIN(100,level+d));[self refresh];[self flush];
}
-(void)slide{[self step:(int)slider.integerValue-level];}
-(void)less{[self step:-5];}
-(void)more{[self step:5];}
-(void)enableKeys{
 if(tap)CGEventTapEnable(tap,true);
 else if(AXIsProcessTrusted()){
  tap=CGEventTapCreate(kCGSessionEventTap,kCGHeadInsertEventTap,kCGEventTapOptionDefault,1ULL<<14,media,NULL);
  if(tap){
   CFRunLoopSourceRef src=CFMachPortCreateRunLoopSource(NULL,tap,0);
   CFRunLoopAddSource(CFRunLoopGetMain(),src,kCFRunLoopCommonModes);
   CFRelease(src);
  }
 }
 keys.state=tap&&CGEventTapIsEnabled(tap);
 keys.title=keys.state?@"F1 and F2 · Enabled":@"Enable F1 and F2…";
}
-(void)permission{
 [self enableKeys];
 if(!keys.state)[NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
}
-(void)startup{
 SMAppService *service=SMAppService.mainAppService;
 NSError *error=nil;
 if(service.status==SMAppServiceStatusEnabled)[service unregisterAndReturnError:&error];
 else if(service.status!=SMAppServiceStatusRequiresApproval)[service registerAndReturnError:&error];
 if(service.status==SMAppServiceStatusRequiresApproval)[SMAppService openSystemSettingsLoginItems];
 if(error)[NSApp presentError:error];
}
-(void)menuWillOpen:(NSMenu*)m{
 [self enableKeys];
 login.state=SMAppService.mainAppService.status==SMAppServiceStatusEnabled;
 if(!ready)[self scan];
}
-(void)changed:(NSNotification*)n{
 [self scan];
 [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(retry) object:nil];
 [self performSelector:@selector(retry) withObject:nil afterDelay:3];
}
-(void)retry{if(!ready)[self scan];}
-(void)quit{[NSApp terminate:nil];}
-(void)applicationDidFinishLaunching:(NSNotification*)n{
 createAV=(Create)dlsym(RTLD_DEFAULT,"IOAVServiceCreateWithService");
 sendAV=(Transfer)dlsym(RTLD_DEFAULT,"IOAVServiceWriteI2C");
 readAV=(Transfer)dlsym(RTLD_DEFAULT,"IOAVServiceReadI2C");
 queue=dispatch_queue_create("feny.monitor",DISPATCH_QUEUE_SERIAL);
 status=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
 status.button.image=[NSImage imageWithSystemSymbolName:@"sun.max.fill" accessibilityDescription:@"Brightness"];
 status.button.imagePosition=NSImageLeft;
 status.menu=[NSMenu new];status.menu.delegate=self;status.menu.autoenablesItems=NO;
 info=[self item:@"Brightness" action:NULL];
 NSView *box=[[NSView alloc]initWithFrame:NSMakeRect(0,0,290,34)];
 slider=[NSSlider sliderWithValue:0 minValue:0 maxValue:100 target:self action:@selector(slide)];
 slider.frame=NSMakeRect(16,6,258,22);slider.continuous=YES;
 [slider setAccessibilityLabel:@"Brightness"];[box addSubview:slider];
 [self item:@"" action:NULL].view=box;
 EventTypeSpec spec={kEventClassKeyboard,kEventHotKeyPressed};
 InstallApplicationEventHandler(arrow,1,&spec,NULL,NULL);
 EventHotKeyRef a=NULL,b=NULL;
 hot=!RegisterEventHotKey(kVK_UpArrow,cmdKey|optionKey,(EventHotKeyID){'Feny',1},GetApplicationEventTarget(),0,&a)
 &&!RegisterEventHotKey(kVK_DownArrow,cmdKey|optionKey,(EventHotKeyID){'Feny',2},GetApplicationEventTarget(),0,&b);
 if(!hot&&a)UnregisterEventHotKey(a);
 up=[self item:hot?@"Brighter     ⌥⌘↑":@"Brighter" action:@selector(more)];
 down=[self item:hot?@"Dimmer         ⌥⌘↓":@"Dimmer" action:@selector(less)];
 if(!hot)[self item:@"Arrow shortcut in use" action:NULL];
 [status.menu addItem:NSMenuItem.separatorItem];
 keys=[self item:@"F1 and F2" action:@selector(permission)];
 login=[self item:@"Launch at Login" action:@selector(startup)];
 [self item:@"Detect Display Again" action:@selector(scan)];
 [status.menu addItem:NSMenuItem.separatorItem];
 [self item:@"Quit MonitorGlow" action:@selector(quit)];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changed:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
 [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(changed:) name:NSWorkspaceScreensDidWakeNotification object:nil];
 [self enableKeys];[self scan];
}
@end
int main(int argc,char **argv){@autoreleasepool{
 if(argc==2&&!strcmp(argv[1],"--test")){
  testRamp();
  uint8_t p[]={0x82,1,16},q[]={0x84,3,16,0,50},r[]={110,136,2,0,16,0,0,100,0,42,0};
  assert(checksum(p,3)==0xac&&checksum(q,5)==0x9a&&decode(r)==42);
  r[3]=1;assert(decode(r)==-1);
  assert(dlsym(RTLD_DEFAULT,"IOAVServiceCreateWithService")&&dlsym(RTLD_DEFAULT,"IOAVServiceWriteI2C")&&dlsym(RTLD_DEFAULT,"IOAVServiceReadI2C"));
  puts("OK");return 0;
 }
 [NSApplication sharedApplication];app=[Controller new];NSApp.delegate=app;[NSApp run];return 0;
}}
