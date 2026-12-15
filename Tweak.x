#import <UIKit/UIKit.h>
#import <sys/sysctl.h>
#import <sys/utsname.h>
#import <theos/IOSMacros.h>
#import <SpringBoard/SBApplicationClassicMode.h>

// iPhone 8 Plus: the 5.5-inch phone behind SBApplicationClassicModePhone5_5.
static NSString *const kFakeModel = @"iPhone";
static const char *const kFakeProductType = "iPhone10,5";
static const char *const kFakeBoardID = "D21AP";

static NSString *const kAppPhoneDomain = @"com.ps.appphone";
static NSString *const kAppPhoneKey = @"AppPhone";

static BOOL bundleForcesPhoneMode(NSString *bundleIdentifier) {
    if (bundleIdentifier.length == 0)
        return NO;
    if ([bundleIdentifier isEqualToString:@"com.apple.springboard"])
        return NO;

    NSDictionary *prefs = [[NSUserDefaults standardUserDefaults] persistentDomainForName:kAppPhoneDomain];
    NSArray *phoneModeApps = prefs[kAppPhoneKey];
    if (![phoneModeApps isKindOfClass:[NSArray class]])
        return NO;
    return [phoneModeApps containsObject:bundleIdentifier];
}

static BOOL gProcessForcesPhoneMode;

static BOOL currentProcessForcesPhoneMode(void) {
    return gProcessForcesPhoneMode;
}

static int fakeSysctlString(void *oldp, size_t *oldlenp, const char *value) {
    size_t needed = strlen(value) + 1;
    if (!oldlenp)
        return -1;
    if (!oldp) {
        *oldlenp = needed;
        return 0;
    }
    if (*oldlenp < needed) {
        *oldlenp = needed;
        errno = ENOMEM;
        return -1;
    }
    memcpy(oldp, value, needed);
    *oldlenp = needed;
    return 0;
}

static const char *fakeHardwareString(const char *name) {
    if (!name)
        return NULL;
    if (strcmp(name, "hw.machine") == 0 || strcmp(name, "hw.product") == 0)
        return kFakeProductType;
    if (strcmp(name, "hw.model") == 0)
        return kFakeBoardID;
    return NULL;
}

// 5.5-inch is the largest phone canvas present since iOS 9. Newer modes are left alone.
static NSInteger phoneClassicMode(NSInteger mode) {
    if (mode > SBApplicationClassicModeNone && mode < SBApplicationClassicModePad)
        return mode;
    return SBApplicationClassicModePhone5_5;
}

@interface SBApplicationInfo : NSObject
@property (nonatomic, readonly) NSString *bundleIdentifier;
@end

@interface SBApplication : NSObject
@property (nonatomic, readonly) NSString *bundleIdentifier;
@end

%group App

%hook UIApplication

+ (BOOL)_shouldBigify {
    if (currentProcessForcesPhoneMode())
        return NO;
    return %orig;
}

%end

%hook UIDevice

- (UIUserInterfaceIdiom)userInterfaceIdiom {
    if (currentProcessForcesPhoneMode())
        return UIUserInterfaceIdiomPhone;
    return %orig;
}

- (NSString *)model {
    if (currentProcessForcesPhoneMode())
        return kFakeModel;
    return %orig;
}

- (NSString *)localizedModel {
    if (currentProcessForcesPhoneMode())
        return kFakeModel;
    return %orig;
}

- (NSString *)systemName {
    if (currentProcessForcesPhoneMode())
        return @"iOS";
    return %orig;
}

%end

%hookf(int, sysctlbyname, const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    const char *fake = currentProcessForcesPhoneMode() ? fakeHardwareString(name) : NULL;
    if (!fake)
        return %orig(name, oldp, oldlenp, newp, newlen);
    return fakeSysctlString(oldp, oldlenp, fake);
}

%hookf(int, sysctl, int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (currentProcessForcesPhoneMode() && name && namelen >= 2 && name[0] == CTL_HW) {
        if (name[1] == HW_MACHINE)
            return fakeSysctlString(oldp, oldlenp, kFakeProductType);
        if (name[1] == HW_MODEL)
            return fakeSysctlString(oldp, oldlenp, kFakeBoardID);
    }
    return %orig(name, namelen, oldp, oldlenp, newp, newlen);
}

%hookf(int, uname, struct utsname *name) {
    int result = %orig(name);
    if (result == 0 && name && currentProcessForcesPhoneMode())
        strlcpy(name->machine, kFakeProductType, sizeof(name->machine));
    return result;
}

%hook UITraitCollection

- (UIUserInterfaceIdiom)userInterfaceIdiom {
    if (currentProcessForcesPhoneMode())
        return UIUserInterfaceIdiomPhone;
    return %orig;
}

%end

%end

%group SpringBoard

%hook SBApplicationInfo

- (BOOL)disablesClassicMode {
    if (bundleForcesPhoneMode(self.bundleIdentifier))
        return NO;
    return %orig;
}

- (BOOL)disableClassicMode {
    if (bundleForcesPhoneMode(self.bundleIdentifier))
        return NO;
    return %orig;
}

%end

%hook SBApplication

- (BOOL)_supportsApplicationType:(NSUInteger)type {
    if (!bundleForcesPhoneMode(self.bundleIdentifier))
        return %orig;
    // Bit 2 is the phone family. Bit 1 is the iPad family.
    if (type & 2)
        return YES;
    if (type & 1)
        return NO;
    return %orig;
}

- (NSInteger)_defaultClassicMode {
    NSInteger mode = %orig;
    if (!bundleForcesPhoneMode(self.bundleIdentifier))
        return mode;
    return phoneClassicMode(mode);
}

- (NSInteger)_classicMode {
    NSInteger mode = %orig;
    if (!bundleForcesPhoneMode(self.bundleIdentifier))
        return mode;
    return phoneClassicMode(mode);
}

%end

%end

%ctor {
    if (IN_SPRINGBOARD) {
        %init(SpringBoard);
    } else {
        gProcessForcesPhoneMode = bundleForcesPhoneMode(NSBundle.mainBundle.bundleIdentifier);
        %init(App);
    }
}
