#import <Foundation/Foundation.h>
#import <os/proc.h>

// This is a live process budget, not total installed memory.
bool harbor_under_pressure() {
    const auto bytes = os_proc_available_memory();
    return (bytes && bytes < 300ull * 1024 * 1024) ||
        NSProcessInfo.processInfo.thermalState >= NSProcessInfoThermalStateSerious;
}

void harbor_prepare() {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSURL *docs = [fm URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *projects = [docs URLByAppendingPathComponent:@"Projects" isDirectory:YES];
    NSError *error = nil;
    if (![fm createDirectoryAtURL:projects withIntermediateDirectories:YES attributes:nil error:&error]) {
        NSLog(@"Cannot create Projects directory: %@", error);
        return;
    }
    // Only seed the original sample once. Never replace the user's edits.
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (![defaults boolForKey:@"seededSkyline1"]) {
        NSURL *source = [NSBundle.mainBundle URLForResource:@"Skyline" withExtension:nil];
        NSURL *dest = [projects URLByAppendingPathComponent:@"Skyline" isDirectory:YES];
        if ([fm fileExistsAtPath:dest.path] || (source && [fm copyItemAtURL:source toURL:dest error:&error])) {
            [defaults setBool:YES forKey:@"seededSkyline1"];
        } else {
            NSLog(@"Unable to seed Skyline: %@", error);
        }
    }
}

#import "drivers/apple_embedded/app_delegate_service.h"
#import "drivers/apple_embedded/godot_view_controller.h"
#import <UIKit/UIKit.h>

// Only files created by EditorResourcePreview in the private cache qualify.
// Never descend into a project or delete imported assets, even on external drives.
static uint64_t preview_files(NSURL *cache, bool remove, NSUInteger *failures) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:
        @"^resthumb-[0-9a-f]{32}(?:_small[.]png|[.]png|[.]txt)$" options:0 error:nil];
    uint64_t total = 0;
    for (NSURL *file in [fm contentsOfDirectoryAtURL:cache includingPropertiesForKeys:
            @[NSURLFileSizeKey, NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey] options:0 error:nil]) {
        @autoreleasepool {
            NSString *name = file.lastPathComponent;
            if (![pattern firstMatchInString:name options:0 range:NSMakeRange(0, name.length)]) continue;
            NSDictionary *attrs = [file resourceValuesForKeys:@[NSURLFileSizeKey, NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey] error:nil];
            if (![attrs[NSURLIsRegularFileKey] boolValue] || [attrs[NSURLIsSymbolicLinkKey] boolValue]) continue;
            if (remove && ![fm removeItemAtURL:file error:nil]) {
                (*failures)++;
                continue;
            }
            total += [attrs[NSURLFileSizeKey] unsignedLongLongValue];
        }
    }
    return total;
}

static NSString *storage_size(uint64_t bytes) {
    return [NSByteCountFormatter stringFromByteCount:(int64_t)bytes countStyle:NSByteCountFormatterCountStyleFile];
}

static void storage_scan(NSURL *cache, BOOL remove) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSFileManager *fm = NSFileManager.defaultManager;
        NSURL *docs = [fm URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
        NSArray *keys = @[NSURLIsRegularFileKey, NSURLFileSizeKey, NSURLIsSymbolicLinkKey];
        uint64_t projects = 0, imports = 0, recovery = 0, other = 0;
        NSDirectoryEnumerator *files = [fm enumeratorAtURL:docs includingPropertiesForKeys:keys
            options:NSDirectoryEnumerationSkipsPackageDescendants errorHandler:nil];
        for (NSURL *url in files) {
            @autoreleasepool {
                NSDictionary *attrs = [url resourceValuesForKeys:keys error:nil];
                if (![attrs[NSURLIsRegularFileKey] boolValue] || [attrs[NSURLIsSymbolicLinkKey] boolValue]) continue;
                uint64_t n = [attrs[NSURLFileSizeKey] unsignedLongLongValue];
                NSString *relative = [url.path substringFromIndex:docs.path.length + 1];
                if ([relative hasPrefix:@"Recovery/"]) recovery += n;
                else if ([relative containsString:@"/.godot/"]) imports += n;
                else if ([relative hasPrefix:@"Projects/"]) projects += n;
                else other += n;
            }
        }
        NSUInteger failed = 0;
        uint64_t previews = preview_files(cache, remove, &failed);
        NSMutableString *summary = [NSMutableString stringWithFormat:
            @"Projects  %@\nGenerated project data  %@\nRecovery  %@\nOther documents  %@\n%@  %@\n\nLocal files only. Clearing thumbnails leaves all project files intact.",
            storage_size(projects), storage_size(imports), storage_size(recovery), storage_size(other),
            remove ? @"Cleared thumbnails" : @"Thumbnails", storage_size(previews)];
        if (failed) [summary appendFormat:@"\n%lu files could not be removed.", (unsigned long)failed];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *root = GDTAppDelegateService.viewController;
            if (!root.view.window || root.presentedViewController) return;
            UIAlertController *panel = [UIAlertController alertControllerWithTitle:@"Harbor storage"
                message:summary preferredStyle:UIAlertControllerStyleAlert];
            if (!remove && previews > 0) {
                [panel addAction:[UIAlertAction actionWithTitle:@"Clear thumbnails" style:UIAlertActionStyleDestructive
                    handler:^(UIAlertAction *a) {
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                            storage_scan(cache, YES);
                        });
                    }]];
            }
            [panel addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
            [root presentViewController:panel animated:YES completion:nil];
        });
    });
}

void harbor_storage(const char *p_cache) {
    NSURL *cache = [NSURL fileURLWithPath:[NSString stringWithUTF8String:p_cache] isDirectory:YES];
    NSString *base = [NSFileManager.defaultManager URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject.URLByResolvingSymlinksInPath.path;
    NSString *path = cache.URLByResolvingSymlinksInPath.path;
    if ([path hasPrefix:[base stringByAppendingString:@"/"]]) storage_scan(cache, NO);
}
