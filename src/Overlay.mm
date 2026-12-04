#import "Overlay.h"

#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>

#include <cfloat>
#include <cmath>

#include "imgui.h"
#include "imgui_impl_metal.h"

static bool gMenuVisible = true;

static UIWindow *GetActiveWindow(void) {
    UIWindow *window = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class]) continue;
            UIWindowScene *ws = (UIWindowScene *)scene;
            if (ws.activationState != UISceneActivationStateForegroundActive) continue;
            for (UIWindow *candidate in ws.windows) {
                if (!candidate.hidden) return candidate;
            }
            if (ws.windows.count > 0) return ws.windows.firstObject;
        }
    }
    window = UIApplication.sharedApplication.keyWindow;
    if (!window && UIApplication.sharedApplication.windows.count > 0) {
        window = UIApplication.sharedApplication.windows.firstObject;
    }
    return window;
}

static CGFloat GetViewScale(MTKView *view) {
    CGFloat scale = view.contentScaleFactor;
    if (scale <= 0.0f && view.window.screen) scale = view.window.screen.scale;
    if (scale <= 0.0f) scale = UIScreen.mainScreen.scale;
    return scale > 0.0f ? scale : 1.0f;
}

static void UpdateDrawableSize(MTKView *view) {
    const CGFloat scale = GetViewScale(view);
    view.contentScaleFactor = scale;
    view.drawableSize = CGSizeMake(view.bounds.size.width * scale,
                                   view.bounds.size.height * scale);
}

static void LoadImGuiFont(ImGuiIO &io) {
    static const ImWchar ranges[] = {
        0x0020, 0x00FF,
        0x0100, 0x017F,
        0
    };
    ImFontConfig config;
    config.OversampleH = 2;
    config.OversampleV = 1;
    config.PixelSnapH = true;

    const char *fontPaths[] = {
        "/System/Library/Fonts/CoreUI/SFUI-Regular.otf",
        "/System/Library/Fonts/Core/SFUI.ttf",
        "/System/Library/Fonts/LanguageSupport/PingFang.ttc",
        "/System/Library/Fonts/Cache/PingFang.ttc"
    };
    ImFont *font = nullptr;
    for (const char *path : fontPaths) {
        font = io.Fonts->AddFontFromFileTTF(path, 16.0f, &config, ranges);
        if (font) break;
    }
    if (!font) {
        ImFontConfig defCfg;
        defCfg.SizePixels = 16.0f;
        font = io.Fonts->AddFontDefault(&defCfg);
    }
    io.FontDefault = font;
}

static void DrawUI(void) {
    const ImGuiViewport *vp = ImGui::GetMainViewport();

    if (gMenuVisible) {
        ImGui::SetNextWindowPos(ImVec2(vp->WorkPos.x + 20.0f, vp->WorkPos.y + 60.0f),
                                ImGuiCond_FirstUseEver);
        ImGui::SetNextWindowSize(ImVec2(360.0f, 240.0f), ImGuiCond_FirstUseEver);
        if (ImGui::Begin("ImGui Overlay")) {
            ImGui::TextUnformatted("Merhaba! Bu arayuz dylib icinde ImGui + Metal ile ciziliyor.");
            ImGui::Text("FPS: %.1f", ImGui::GetIO().Framerate);
            ImGui::Separator();

            static bool sampleCheckbox = true;
            static float sampleSlider = 0.5f;
            ImGui::Checkbox("Ornek secenek", &sampleCheckbox);
            ImGui::SliderFloat("Ornek deger", &sampleSlider, 0.0f, 1.0f);
            ImGui::Spacing();

            if (ImGui::Button("Menuyu gizle")) {
                gMenuVisible = false;
            }
        }
        ImGui::End();
    } else {
        ImGui::SetNextWindowPos(ImVec2(vp->WorkPos.x + 20.0f, vp->WorkPos.y + 60.0f),
                                ImGuiCond_Always);
        ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(8.0f, 6.0f));
        ImGui::Begin("##toggle", nullptr,
                     ImGuiWindowFlags_NoDecoration |
                     ImGuiWindowFlags_AlwaysAutoResize |
                     ImGuiWindowFlags_NoSavedSettings |
                     ImGuiWindowFlags_NoNav |
                     ImGuiWindowFlags_NoMove);
        if (ImGui::Button("Menu", ImVec2(56.0f, 32.0f))) {
            gMenuVisible = true;
        }
        ImGui::End();
        ImGui::PopStyleVar();
    }
}

@interface PassthroughMTKView : MTKView
@end

@implementation PassthroughMTKView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hitView = [super hitTest:point withEvent:event];
    if (hitView != self) return hitView;
    if (!ImGui::GetCurrentContext()) return nil;
    ImGuiIO &io = ImGui::GetIO();
    io.MousePos = ImVec2((float)point.x, (float)point.y);
    return io.WantCaptureMouse ? self : nil;
}
@end

@interface OverlayController () <MTKViewDelegate>
@property (nonatomic, strong) PassthroughMTKView *mtkView;
@property (nonatomic, strong) id<MTLDevice> device;
@property (nonatomic, strong) id<MTLCommandQueue> commandQueue;
@end

@implementation OverlayController

+ (instancetype)shared {
    static OverlayController *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OverlayController alloc] init];
    });
    return instance;
}

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        _device = MTLCreateSystemDefaultDevice();
        if (!_device) return nil;
        _commandQueue = [_device newCommandQueue];
    }
    return self;
}

- (void)loadView {
    PassthroughMTKView *v = [[PassthroughMTKView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    v.opaque = NO;
    v.framebufferOnly = NO;
    v.multipleTouchEnabled = NO;
    v.exclusiveTouch = YES;
    v.autoResizeDrawable = YES;
    v.enableSetNeedsDisplay = NO;
    v.paused = NO;
    v.preferredFramesPerSecond = 60;
    self.view = v;
    self.mtkView = v;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.mtkView.device = self.device;
    self.mtkView.delegate = self;
    self.mtkView.clearColor = MTLClearColorMake(0, 0, 0, 0);
    self.mtkView.backgroundColor = UIColor.clearColor;
    self.mtkView.clipsToBounds = YES;

    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(onResignActive:)
                   name:UIApplicationWillResignActiveNotification object:nil];
    [center addObserver:self selector:@selector(onBecomeActive:)
                   name:UIApplicationDidBecomeActiveNotification object:nil];
    [center addObserver:self selector:@selector(onForeground:)
                   name:UIApplicationWillEnterForegroundNotification object:nil];
    [center addObserver:self selector:@selector(onBackground:)
                   name:UIApplicationDidEnterBackgroundNotification object:nil];

    UpdateDrawableSize(self.mtkView);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.mtkView.frame = self.view.bounds;
    UpdateDrawableSize(self.mtkView);
}

- (void)attach {
    UIWindow *window = GetActiveWindow();
    if (!window) return;
    if (self.view.superview != window) {
        [self.view removeFromSuperview];
        self.view.frame = window.bounds;
        self.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [window addSubview:self.view];
    }
    [window bringSubviewToFront:self.view];
    self.view.hidden = NO;
    self.view.userInteractionEnabled = YES;
    UpdateDrawableSize(self.mtkView);
    [self resetImGuiTouchState];
}

- (void)drawInMTKView:(MTKView *)view {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        IMGUI_CHECKVERSION();
        ImGui::CreateContext();
        ImGuiIO &io = ImGui::GetIO();
        io.IniFilename = nullptr;
        ImGui::StyleColorsDark();
        LoadImGuiFont(io);
        ImGui_ImplMetal_Init(self.device);
    });

    UpdateDrawableSize(view);

    ImGuiIO &io = ImGui::GetIO();
    io.DisplaySize = ImVec2((float)view.bounds.size.width, (float)view.bounds.size.height);
    const CGFloat fbScale = GetViewScale(view);
    io.DisplayFramebufferScale = ImVec2((float)fbScale, (float)fbScale);
    io.DeltaTime = 1.0f / 60.0f;

    id<MTLCommandBuffer> cb = [self.commandQueue commandBuffer];
    MTLRenderPassDescriptor *rp = view.currentRenderPassDescriptor;
    if (rp == nil) { [cb commit]; return; }

    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
    ImGui_ImplMetal_NewFrame(rp);
    ImGui::NewFrame();
    DrawUI();
    ImGui::Render();
    ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(), cb, enc);
    [enc endEncoding];
    [cb presentDrawable:view.currentDrawable];
    [cb commit];
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {}

- (void)onResignActive:(NSNotification *)n { [self resetImGuiTouchState]; }
- (void)onBecomeActive:(NSNotification *)n { [self attach]; }
- (void)onForeground:(NSNotification *)n { [self attach]; }
- (void)onBackground:(NSNotification *)n { [self resetImGuiTouchState]; }

- (void)resetImGuiTouchState {
    if (!ImGui::GetCurrentContext()) return;
    ImGuiIO &io = ImGui::GetIO();
    io.MouseDown[0] = false;
    io.MouseDown[1] = false;
    io.MouseDown[2] = false;
    io.MousePos = ImVec2(-FLT_MAX, -FLT_MAX);
}

- (void)updateIOWithTouchEvent:(UIEvent *)event {
    if (!ImGui::GetCurrentContext()) return;
    ImGuiIO &io = ImGui::GetIO();
    UITouch *anyTouch = event.allTouches.anyObject;
    if (!anyTouch) { io.MouseDown[0] = false; return; }
    CGPoint p = [anyTouch locationInView:self.view];
    io.MousePos = ImVec2((float)p.x, (float)p.y);
    BOOL active = NO;
    for (UITouch *t in event.allTouches) {
        if (t.phase != UITouchPhaseEnded && t.phase != UITouchPhaseCancelled) {
            active = YES; break;
        }
    }
    io.MouseDown[0] = active;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self updateIOWithTouchEvent:event]; }
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self updateIOWithTouchEvent:event]; }
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self updateIOWithTouchEvent:event]; }
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event { [self updateIOWithTouchEvent:event]; }

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

@end
