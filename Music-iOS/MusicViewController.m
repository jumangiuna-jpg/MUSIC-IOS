#import "MusicViewController.h"

@interface MusicViewController ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) NSArray *tracks;
@end

@implementation MusicViewController

- (NSString *)docs {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Music iOS";
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    self.table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.table.dataSource = self;
    self.table.delegate = self;
    [self.view addSubview:self.table];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(addURL)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemPause target:self action:@selector(toggle)];
    [self reload];
}

- (void)reload {
    NSArray *all = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[self docs] error:nil];
    NSArray *ext = @[@"mp3", @"m4a", @"aac", @"wav", @"aif", @"caf"];
    NSMutableArray *found = [NSMutableArray array];
    for (NSString *f in all) {
        if ([ext containsObject:[[f pathExtension] lowercaseString]]) [found addObject:f];
    }
    self.tracks = found;
    [self.table reloadData];
}

- (void)addURL {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Añadir canción" message:@"Enlace directo al audio" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *t) { t.placeholder = @"http://192.168.43.1:8000/cancion.mp3"; t.keyboardType = UIKeyboardTypeURL; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Descargar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        [self download:[[a.textFields firstObject] text]];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)download:(NSString *)text {
    NSURL *url = [NSURL URLWithString:text];
    if (!url) url = [NSURL URLWithString:[text stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLFragmentAllowedCharacterSet]]];
    if (!url) return;
    self.title = @"Descargando...";
    NSString *dest = [[self docs] stringByAppendingPathComponent:[url lastPathComponent]];
    [[[NSURLSession sharedSession] downloadTaskWithURL:url completionHandler:^(NSURL *tmp, NSURLResponse *r, NSError *e) {
        BOOL ok = tmp && !e && [(NSHTTPURLResponse *)r statusCode] == 200;
        if (ok) {
            [[NSFileManager defaultManager] removeItemAtPath:dest error:nil];
            ok = [[NSFileManager defaultManager] moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:dest] error:nil];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.title = ok ? @"Music iOS" : @"Error al descargar";
            [self reload];
        });
    }] resume];
}

- (void)toggle {
    if (self.player.rate > 0) [self.player pause];
    else [self.player play];
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"c"];
    if (!c) c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    c.textLabel.text = [self.tracks[p.row] stringByDeletingPathExtension];
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    NSString *path = [[self docs] stringByAppendingPathComponent:self.tracks[p.row]];
    self.player = [AVPlayer playerWithURL:[NSURL fileURLWithPath:path]];
    [self.player play];
    self.title = [self.tracks[p.row] stringByDeletingPathExtension];
}
@end
