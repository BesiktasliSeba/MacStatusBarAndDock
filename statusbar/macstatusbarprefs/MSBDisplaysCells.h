// MSBDisplaysCells.h -- the cells of Settings > Displays (MSBDisplaysController.m): the picture of the iPad and its display, a row with a menu, the
// Resolution tiles, a slider with its title beside it. Each reads its values from its row's properties and hands a choice to the row's setter.
#import <UIKit/UIKit.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>

#define kMSBDispOptions   @"msbOptions"     // menu and tiles: [{value, title, sub?, font?}]
#define kMSBDispDisplays  @"msbDisplays"    // picture: [{key, name, sub, aspect, extended}], the iPad first
#define kMSBDispChosen    @"msbChosen"      // picture: the key of the display whose settings are below
#define kMSBDispSide      @"msbSide"        // picture: where the display stands (common/PointerCross.h)
#define kMSBDispDrag      @"msbDrag"        // picture: YES = a display can be dragged to another side
#define kMSBDispAgain     @"msbAgain"       // menu: YES = the value shown can be chosen again (a kept Rotation the display does not have now: SpringBoard decides)
#define kMSBDispOwnName   @"msbOwnName"     // name: the display's own name, shown grey while the field is empty
#define kMSBDispChoices   @"msbChoices"     // slider: the names of its steps (none: any value from min to max)

// (their values are numbers and never the text beside a title)
@interface MSBDisplaysCell : PSTableCell
@end
@interface MSBDisplaysPictureCell : MSBDisplaysCell
@property (nonatomic, readonly) BOOL msb_dragging;
@end
@interface MSBDisplaysMenuCell : MSBDisplaysCell
@end
@interface MSBDisplaysTilesCell : MSBDisplaysCell
@end
@interface MSBDisplaysSliderCell : MSBDisplaysCell
@property (nonatomic, readonly) BOOL msb_dragging;
@end
// A display's name, typed in place: Return or leaving the field writes it.
@interface MSBDisplaysNameCell : MSBDisplaysCell <UITextFieldDelegate>
@property (nonatomic, readonly) BOOL msb_typing;
@end
// A remembered display: its name and the lines under it (the row's value, one or two lines).
@interface MSBDisplaysListedCell : MSBDisplaysCell
+ (CGFloat)msb_heightForLines:(int)lines;
@end
// The picture's cell hands its two answers to the page.
@protocol MSBDisplaysPictureTarget <NSObject>
- (void)msb_pictureChose:(NSString *)display;
- (void)msb_pictureSide:(int)side;
@end
