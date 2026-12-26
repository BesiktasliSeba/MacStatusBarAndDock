// DownloadSaveSheet.m -- the Mac's save sheet for one download: Save As, Where (Desktop, Downloads, Documents, the last folders used, Other...), Cancel, Save.
// Stock controls: a text field, UIButton's own pop-up menu, the system's folder picker behind Other... It only answers a question: no file is touched here.
// Return saves, Escape and Command-period cancel. It unfolds from the top of the app's window as a sheet does on a Mac (common/MotionSprings.h).
#import "DownloadSaveSheet.h"
#import <objc/message.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include "../common/DownloadPlace.h"
#include "../common/ReduceMotion.h"
#include "../common/Composing.h"

static NSString *const kMABSaveSheetPlace = @"msbdSaveSheetPlace";      // (the app's own defaults: the place used last, and the last folders)
static NSString *const kMABSaveSheetRecents = @"msbdSaveSheetFolders";

static BOOL MABSaveSheetKeyboardAttached(void) {   // (with a hardware keyboard the name is ready to be typed over, as on a Mac; without one no keyboard comes up by itself)
    BOOL (*fn)(void) = (BOOL (*)(void))dlsym(RTLD_DEFAULT, "GSEventIsHardwareKeyboardAttached");
    return fn && fn();
}

@interface MABSaveSheet () <UITextFieldDelegate, UIDocumentPickerDelegate>
@end

@implementation MABSaveSheet {
    NSString *_name;
    BOOL _remember;
    MABSaveSheetDone _done;
    UIView *_dim, *_panel;
    UITextField *_field;
    UIButton *_where, *_save;
    NSString *_place, *_folder, *_folderName;
    NSData *_mark;   // (the chosen folder's bookmark: the app's own access to it)
    NSArray<NSDictionary *> *_recents;
    __weak UIWindow *_keyBefore;   // (the window that had the keyboard's keys before the sheet; nil: the sheet's own window had them)
    BOOL _closing;
}

- (instancetype)initWithName:(NSString *)name remember:(BOOL)remember done:(MABSaveSheetDone)done {
    if ((self = [super initWithNibName:nil bundle:nil])) {
        _name = [name copy]; _remember = remember; _done = [done copy];
        self.modalPresentationStyle = UIModalPresentationOverFullScreen;
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        _recents = MSBDSaveToRecents([d objectForKey:kMABSaveSheetRecents], nil, nil);
        id last = [d objectForKey:kMABSaveSheetPlace];
        _place = kMSBDSaveToInDownloads;
        if ([last isEqual:kMSBDSaveToInDesktop] || [last isEqual:kMSBDSaveToInDocuments]) _place = last;
        else if ([last isKindOfClass:[NSString class]] && [last isAbsolutePath])
            for (NSDictionary *r in _recents) if ([r[@"p"] isEqualToString:last]) { _place = kMSBDSaveToFolder; _folder = r[@"p"]; _folderName = r[@"n"]; _mark = r[@"m"]; }
    }
    return self;
}
- (void)dealloc { [self answer:nil abandoned:YES]; }
- (void)answer:(NSDictionary *)choice abandoned:(BOOL)abandoned {   // (once, whatever happens)
    MABSaveSheetDone done = _done;
    _done = nil;
    if (done) done(choice, abandoned);
}

// ---- the panel ----
static UILabel *MABSaveSheetLabel(NSString *text) {
    UILabel *l = [UILabel new];
    l.text = text; l.font = [UIFont systemFontOfSize:15.0]; l.textColor = [UIColor labelColor]; l.textAlignment = NSTextAlignmentRight;
    [l setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [l setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    l.isAccessibilityElement = NO;   // (the field and the button say it themselves)
    return l;
}
- (UIButton *)buttonWithTitle:(NSString *)title filled:(BOOL)filled action:(SEL)action {
    UIButtonConfiguration *c = filled ? [UIButtonConfiguration filledButtonConfiguration] : [UIButtonConfiguration grayButtonConfiguration];
    c.title = title;
    c.contentInsets = NSDirectionalEdgeInsetsMake(6, 16, 6, 16);
    if (!filled) c.baseForegroundColor = [UIColor labelColor];
    UIButton *b = [UIButton buttonWithConfiguration:c primaryAction:nil];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    b.pointerInteractionEnabled = YES;
    return b;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    UIView *v = self.view;
    v.backgroundColor = [UIColor clearColor];
    _dim = [[UIView alloc] initWithFrame:v.bounds];
    _dim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.2];
    [v addSubview:_dim];

    _panel = [UIView new];
    _panel.translatesAutoresizingMaskIntoConstraints = NO;
    _panel.layer.shadowColor = [UIColor blackColor].CGColor; _panel.layer.shadowOpacity = 0.28; _panel.layer.shadowRadius = 22; _panel.layer.shadowOffset = CGSizeMake(0, 10);
    _panel.accessibilityViewIsModal = YES;
    [v addSubview:_panel];
    UIVisualEffectView *glass = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    glass.translatesAutoresizingMaskIntoConstraints = NO;
    glass.layer.cornerRadius = 14; glass.layer.cornerCurve = kCACornerCurveContinuous; glass.clipsToBounds = YES;
    [_panel addSubview:glass];
    UIView *in = glass.contentView;

    _field = [UITextField new];
    _field.text = _name; _field.font = [UIFont systemFontOfSize:15.0];
    _field.borderStyle = UITextBorderStyleRoundedRect;
    _field.autocorrectionType = UITextAutocorrectionTypeNo; _field.autocapitalizationType = UITextAutocapitalizationTypeNone; _field.spellCheckingType = UITextSpellCheckingTypeNo;
    _field.returnKeyType = UIReturnKeyDone; _field.enablesReturnKeyAutomatically = YES;
    _field.delegate = self; _field.accessibilityLabel = @"Save As";
    [_field addTarget:self action:@selector(nameChanged) forControlEvents:UIControlEventEditingChanged];

    UIButtonConfiguration *wc = [UIButtonConfiguration grayButtonConfiguration];
    wc.baseForegroundColor = [UIColor labelColor];
    wc.image = [UIImage systemImageNamed:@"chevron.up.chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold]];
    wc.imagePlacement = NSDirectionalRectEdgeTrailing; wc.imagePadding = 8;
    wc.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 10);
    wc.titleLineBreakMode = NSLineBreakByTruncatingMiddle;
    _where = [UIButton buttonWithConfiguration:wc primaryAction:nil];
    _where.contentHorizontalAlignment = UIControlContentHorizontalAlignmentFill;
    _where.showsMenuAsPrimaryAction = YES; _where.pointerInteractionEnabled = YES;
    _where.accessibilityLabel = @"Where";
    UIButton *more = [self buttonWithTitle:@"" filled:NO action:@selector(chooseOther)];
    UIButtonConfiguration *mc = more.configuration;
    mc.title = nil; mc.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold]];
    mc.contentInsets = NSDirectionalEdgeInsetsMake(6, 9, 6, 9);
    more.configuration = mc;
    more.accessibilityLabel = @"Choose Another Folder";
    [more setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [more setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIButton *cancel = [self buttonWithTitle:@"Cancel" filled:NO action:@selector(cancel)];
    _save = [self buttonWithTitle:@"Save" filled:YES action:@selector(save)];
    UILabel *as = MABSaveSheetLabel(@"Save As:"), *at = MABSaveSheetLabel(@"Where:");
    for (UIView *s in @[as, at, _field, _where, more, cancel, _save]) { s.translatesAutoresizingMaskIntoConstraints = NO; [in addSubview:s]; }

    NSLayoutConstraint *wide = [_panel.widthAnchor constraintEqualToConstant:460];
    wide.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [_panel.topAnchor constraintEqualToAnchor:v.safeAreaLayoutGuide.topAnchor constant:12],
        [_panel.centerXAnchor constraintEqualToAnchor:v.safeAreaLayoutGuide.centerXAnchor],
        [_panel.widthAnchor constraintLessThanOrEqualToAnchor:v.safeAreaLayoutGuide.widthAnchor constant:-24], wide,
        [glass.topAnchor constraintEqualToAnchor:_panel.topAnchor], [glass.bottomAnchor constraintEqualToAnchor:_panel.bottomAnchor],
        [glass.leadingAnchor constraintEqualToAnchor:_panel.leadingAnchor], [glass.trailingAnchor constraintEqualToAnchor:_panel.trailingAnchor],
        [as.leadingAnchor constraintEqualToAnchor:in.leadingAnchor constant:20], [at.leadingAnchor constraintEqualToAnchor:as.leadingAnchor],
        [at.widthAnchor constraintEqualToAnchor:as.widthAnchor],
        [_field.topAnchor constraintEqualToAnchor:in.topAnchor constant:20], [_field.heightAnchor constraintEqualToConstant:34],
        [_field.leadingAnchor constraintEqualToAnchor:as.trailingAnchor constant:10], [_field.trailingAnchor constraintEqualToAnchor:in.trailingAnchor constant:-20],
        [as.centerYAnchor constraintEqualToAnchor:_field.centerYAnchor],
        [_where.topAnchor constraintEqualToAnchor:_field.bottomAnchor constant:12], [_where.heightAnchor constraintEqualToConstant:34],
        [_where.leadingAnchor constraintEqualToAnchor:_field.leadingAnchor], [_where.trailingAnchor constraintEqualToAnchor:more.leadingAnchor constant:-8],
        [at.centerYAnchor constraintEqualToAnchor:_where.centerYAnchor],
        [more.trailingAnchor constraintEqualToAnchor:_field.trailingAnchor], [more.centerYAnchor constraintEqualToAnchor:_where.centerYAnchor], [more.heightAnchor constraintEqualToConstant:34],
        [_save.topAnchor constraintEqualToAnchor:_where.bottomAnchor constant:20], [_save.trailingAnchor constraintEqualToAnchor:_field.trailingAnchor],
        [_save.heightAnchor constraintEqualToConstant:34], [_save.bottomAnchor constraintEqualToAnchor:in.bottomAnchor constant:-20],
        [cancel.trailingAnchor constraintEqualToAnchor:_save.leadingAnchor constant:-10], [cancel.centerYAnchor constraintEqualToAnchor:_save.centerYAnchor],
        [cancel.heightAnchor constraintEqualToConstant:34],
        [_save.widthAnchor constraintGreaterThanOrEqualToConstant:84], [cancel.widthAnchor constraintGreaterThanOrEqualToConstant:84],
    ]];
    [self showPlace];
    if (!MSBReduceMotion()) _panel.transform = CGAffineTransformMakeTranslation(0, -36);
    _panel.alpha = 0; _dim.alpha = 0;
}
- (void)appear {
    [self loadViewIfNeeded];
    [self.view layoutIfNeeded];
    [UIView animateWithDuration:kMSBDFadeTime animations:^{ self->_panel.alpha = 1; self->_dim.alpha = 1; }];
    MSBAnimateSpring(kMSBDSpringArrive, 0, UIViewAnimationOptionAllowUserInteraction, ^{ self->_panel.transform = CGAffineTransformIdentity; }, nil);
    // The web engine shows its question in a window that is not the key window: Escape, Return and a typed name would go to the page.
    UIWindow *w = self.view.window;
    if (w && !w.isKeyWindow) {
        for (UIWindow *o in w.windowScene.windows) if (o.isKeyWindow) _keyBefore = o;
        [w makeKeyWindow];
    }
    if (MABSaveSheetKeyboardAttached()) [_field becomeFirstResponder];
    else [self becomeFirstResponder];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, _field);
}
- (void)leaveWith:(NSDictionary *)choice {
    if (_closing) return;
    _closing = YES;
    [_field resignFirstResponder];
    [UIView animateWithDuration:kMSBDLeaveTime delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        self->_panel.alpha = 0; self->_dim.alpha = 0;
        if (!MSBReduceMotion()) self->_panel.transform = CGAffineTransformMakeTranslation(0, -24);
    } completion:^(BOOL f) {
        [self->_keyBefore makeKeyWindow];
        [self dismissViewControllerAnimated:NO completion:^{ [self answer:choice abandoned:NO]; }];
        if (!self.presentingViewController) [self answer:choice abandoned:NO];   // (already taken away: the answer still counts)
    }];
}

// ---- Where ----
- (NSString *)placeTitle {
    return [_place isEqualToString:kMSBDSaveToInDesktop] ? @"Desktop" : [_place isEqualToString:kMSBDSaveToInDocuments] ? @"Documents"
         : [_place isEqualToString:kMSBDSaveToFolder] ? _folderName : @"Downloads";
}
- (UIAction *)place:(NSString *)place folder:(NSString *)folder mark:(NSData *)mark title:(NSString *)title image:(NSString *)image {
    __weak MABSaveSheet *ws = self;
    UIAction *a = [UIAction actionWithTitle:title image:[UIImage systemImageNamed:image] identifier:nil handler:^(UIAction *x) { [ws setPlace:place folder:folder mark:mark name:title]; }];
    a.state = [_place isEqualToString:place] && (!folder || [folder isEqualToString:_folder]) ? UIMenuElementStateOn : UIMenuElementStateOff;
    return a;
}
- (void)setPlace:(NSString *)place folder:(NSString *)folder mark:(NSData *)mark name:(NSString *)name {
    _place = place; _folder = folder; _mark = mark; _folderName = folder ? name : nil;
    [self showPlace];
}
- (void)showPlace {
    UIButtonConfiguration *c = _where.configuration;
    c.title = [self placeTitle];
    _where.configuration = c;
    _where.accessibilityValue = [self placeTitle];
    NSMutableArray *parts = [NSMutableArray array];
    [parts addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[
        [self place:kMSBDSaveToInDesktop folder:nil mark:nil title:@"Desktop" image:@"menubar.dock.rectangle"],
        [self place:kMSBDSaveToInDownloads folder:nil mark:nil title:@"Downloads" image:@"arrow.down.circle"],
        [self place:kMSBDSaveToInDocuments folder:nil mark:nil title:@"Documents" image:@"doc"] ]]];
    NSMutableArray *r = [NSMutableArray array];
    for (NSDictionary *d in _recents) [r addObject:[self place:kMSBDSaveToFolder folder:d[@"p"] mark:d[@"m"] title:d[@"n"] image:@"folder"]];
    if (r.count) [parts addObject:[UIMenu menuWithTitle:@"Recent Places" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:r]];
    __weak MABSaveSheet *ws = self;
    UIAction *other = [UIAction actionWithTitle:@"Other…" image:nil identifier:nil handler:^(UIAction *a) { [ws chooseOther]; }];
    [parts addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[other]]];
    _where.menu = [UIMenu menuWithTitle:@"" children:parts];
}
- (void)chooseOther {   // (the system's own browser for a folder: every place of the Files app)
    id folder = ((id (*)(id, SEL, id))objc_msgSend)((id)objc_getClass("UTType"), NSSelectorFromString(@"typeWithIdentifier:"), @"public.folder");
    if (!folder || _closing) return;
    UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[folder] asCopy:NO];
    p.delegate = self; p.allowsMultipleSelection = NO;
    [self presentViewController:p animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *u = urls.firstObject;
    if (!u.isFileURL || !u.path.isAbsolutePath) return;
    NSString *shown = nil;
    BOOL scoped = [u startAccessingSecurityScopedResource];
    [u getResourceValue:&shown forKey:NSURLLocalizedNameKey error:nil];
    NSData *mark = [u bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
    if (scoped) [u stopAccessingSecurityScopedResource];
    NSString *name = shown.length ? shown : u.lastPathComponent;
    _recents = MSBDSaveToRecentsWith(_recents, u.path, name, mark);
    [self setPlace:kMSBDSaveToFolder folder:u.path mark:mark name:name];
}

// ---- the answers ----
- (void)nameChanged { _save.enabled = [_field.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length > 0; }
- (void)save {
    if (_closing || !_save.enabled) return;
    if (_remember) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        [d setObject:_folder ?: _place forKey:kMABSaveSheetPlace];
        [d setObject:MSBDSaveToRecentsWith(_recents, _folder, _folderName, _mark) forKey:kMABSaveSheetRecents];
    }
    NSMutableDictionary *c = [@{ @"to": _place } mutableCopy];
    c[@"folder"] = _folder;
    c[@"mark"] = _mark;
    c[@"name"] = MSBDSaveToName(_field.text, _name);
    [self leaveWith:c];
}
- (void)cancel { [self leaveWith:nil]; }
- (BOOL)accessibilityPerformEscape { [self cancel]; return YES; }
- (BOOL)textFieldShouldReturn:(UITextField *)f { [self save]; return NO; }
- (void)textFieldDidBeginEditing:(UITextField *)f {   // (the name without its extension is selected, as on a Mac)
    NSUInteger stem = f.text.stringByDeletingPathExtension.length;
    dispatch_async(dispatch_get_main_queue(), ^{
        UITextPosition *a = f.beginningOfDocument, *b = [f positionFromPosition:a offset:(NSInteger)stem];
        if (b) f.selectedTextRange = [f textRangeFromPosition:a toPosition:b];
    });
}
- (BOOL)canBecomeFirstResponder { return YES; }
- (NSArray<UIKeyCommand *> *)keyCommands {
    if (MSBDComposing(_field)) return @[];   // (an input method's word: Esc takes that back first, Composing.h)
    NSMutableArray *k = [NSMutableArray array];
    if (!_field.isEditing) [k addObject:[UIKeyCommand keyCommandWithInput:@"\r" modifierFlags:0 action:@selector(save)]];
    [k addObject:[UIKeyCommand keyCommandWithInput:UIKeyInputEscape modifierFlags:0 action:@selector(cancel)]];
    [k addObject:[UIKeyCommand keyCommandWithInput:@"." modifierFlags:UIKeyModifierCommand action:@selector(cancel)]];
    for (UIKeyCommand *c in k) c.wantsPriorityOverSystemBehavior = YES;
    return k;
}
@end
