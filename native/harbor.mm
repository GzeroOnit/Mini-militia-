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
