#import "MusicViewController.h"

@interface MusicViewController ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSMutableArray *tracks;
@property (nonatomic, strong) NSURL *currentURL;
@end

@implementation MusicViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Music iOS";
    self.view.backgroundColor = [UIColor colorWithRed:0.035 green:0.025 blue:0.09 alpha:1.0];
    self.tracks = [NSMutableArray array];
    [self buildInterface];
}

- (void)buildInterface {
    UILabel *heading = [[UILabel alloc] initWithFrame:CGRectMake(20, 24, self.view.bounds.size.width-40, 38)];
    heading.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    heading.text = @"Tu música, a tu manera";
    heading.textColor = [UIColor whiteColor];
    heading.font = [UIFont boldSystemFontOfSize:24];
    [self.view addSubview:heading];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 68, self.view.bounds.size.width-40, 28)];
    self.statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.statusLabel.text = @"Añade canciones almacenadas en tu iPad";
    self.statusLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1];
    self.statusLabel.font = [UIFont systemFontOfSize:13];
    [self.view addSubview:self.statusLabel];

    UIButton *add = [UIButton buttonWithType:UIButtonTypeSystem];
    add.frame = CGRectMake(20, 112, self.view.bounds.size.width-40, 48);
    add.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [add setTitle:@"＋  Añadir música local" forState:UIControlStateNormal];
    add.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [add setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    add.backgroundColor = [UIColor colorWithRed:0.48 green:0.12 blue:0.88 alpha:1];
    add.layer.cornerRadius = 12;
    [add addTarget:self action:@selector(importMusic) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:add];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 178, self.view.bounds.size.width, self.view.bounds.size.height-270) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:0.12];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];

    self.playButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playButton.frame = CGRectMake(20, self.view.bounds.size.height-76, self.view.bounds.size.width-40, 48);
    self.playButton.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleWidth;
    [self.playButton setTitle:@"▶  Reproducir" forState:UIControlStateNormal];
    [self.playButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.playButton.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    self.playButton.backgroundColor = [UIColor colorWithRed:0.05 green:0.48 blue:0.92 alpha:1];
    self.playButton.layer.cornerRadius = 12;
    [self.playButton addTarget:self action:@selector(togglePlayback) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playButton];
}

- (void)importMusic {
    NSArray *types = [NSArray arrayWithObjects:@"public.audio", @"public.mp3", @"public.mpeg-4-audio", nil];
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:types inMode:UIDocumentPickerModeImport];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url {
    NSString *name = [[url lastPathComponent] stringByDeletingPathExtension];
    NSDictionary *track = [NSDictionary dictionaryWithObjectsAndKeys:name, @"name", url, @"url", nil];
    [self.tracks addObject:track];
    [self.tableView reloadData];
    self.statusLabel.text = [NSString stringWithFormat:@"%lu canción(es) en la lista", (unsigned long)self.tracks.count];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier = @"TrackCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    NSDictionary *track = [self.tracks objectAtIndex:indexPath.row];
    cell.textLabel.text = [track objectForKey:@"name"];
    cell.textLabel.textColor = [UIColor whiteColor];
    cell.detailTextLabel.text = @"Audio local";
    cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1];
    cell.backgroundColor = [UIColor clearColor];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *track = [self.tracks objectAtIndex:indexPath.row];
    self.currentURL = [track objectForKey:@"url"];
    self.player = [AVPlayer playerWithURL:self.currentURL];
    [self.player play];
    [self.playButton setTitle:@"Ⅱ  Pausar" forState:UIControlStateNormal];
    self.statusLabel.text = [track objectForKey:@"name"];
}

- (void)togglePlayback {
    if (!self.player) {
        if (self.tracks.count > 0) {
            [self tableView:self.tableView didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
        } else {
            self.statusLabel.text = @"Primero añade una canción local";
        }
        return;
    }
    if (self.player.rate > 0.0) {
        [self.player pause];
        [self.playButton setTitle:@"▶  Reproducir" forState:UIControlStateNormal];
    } else {
        [self.player play];
        [self.playButton setTitle:@"Ⅱ  Pausar" forState:UIControlStateNormal];
    }
}
@end
