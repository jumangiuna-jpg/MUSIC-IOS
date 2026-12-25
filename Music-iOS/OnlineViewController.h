#import <UIKit/UIKit.h>

@interface OnlineViewController : UITableViewController <UISearchBarDelegate>
@property (nonatomic, copy) void (^onPlay)(NSURL *url, NSString *title, NSString *artist);
@property (nonatomic, copy) void (^onDownload)(NSURL *url, NSString *name, void (^done)(NSString *error));
@end
