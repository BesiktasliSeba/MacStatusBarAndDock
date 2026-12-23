// DownloadSaveSheet.h -- the Mac's save sheet for one download (Save Downloads To > Ask for Each Download, F64). Used by DownloadPlaceBridge.m only.
#import <UIKit/UIKit.h>

// choice: @{ to: a place of common/DownloadPlace.h, folder: (for another folder), name: (only when it was changed) }; nil: Cancel.
// abandoned: the sheet went away without an answer (its window closed): nobody said anything.
typedef void (^MABSaveSheetDone)(NSDictionary *choice, BOOL abandoned);

@interface MABSaveSheet : UIViewController
- (instancetype)initWithName:(NSString *)name remember:(BOOL)remember done:(MABSaveSheetDone)done;
- (void)appear;   // (after it was presented without an animation)
@end
