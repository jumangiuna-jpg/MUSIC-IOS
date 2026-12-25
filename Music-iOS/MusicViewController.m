#import "MusicViewController.h"
#import "OnlineViewController.h"
#import <MediaPlayer/MediaPlayer.h>
#import <CoreMedia/CoreMedia.h>
#define RGB(r,g,b) [UIColor colorWithRed:r/255.0 green:g/255.0 blue:b/255.0 alpha:1]

@interface MusicViewController ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) NSArray *tracks;
@property (nonatomic, strong) NSMutableDictionary *info;
@property (nonatomic, strong) NSString *current;
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) UIImageView *cover;
@property (nonatomic, strong) UILabel *name, *artist, *elapsed, *total, *empty;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) UIButton *prevB, *playB, *nextB, *mixB;
@property (nonatomic) BOOL shuffle;
@end

@implementation MusicViewController

- (NSString *)docs {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
}

- (UIImage *)thumb:(UIImage *)img {
    CGRect r = CGRectMake(0, 0, 130, 130);
    UIGraphicsBeginImageContextWithOptions(r.size, YES, 0);
    if (img) [img drawInRect:r];
    else {
        [RGB(88,40,170) setFill];
        UIRectFill(r);
        [@"♫" drawInRect:CGRectMake(35, 20, 90, 100) withAttributes:@{NSFontAttributeName:[UIFont systemFontOfSize:72], NSForegroundColorAttributeName:[UIColor whiteColor]}];
    }
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

- (NSDictionary *)meta:(NSString *)file {
    if (self.info[file]) return self.info[file];
    NSString *title = [file stringByDeletingPathExtension], *artist = @"Artista desconocido";
    UIImage *art = nil;
    AVURLAsset *a = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:[[self docs] stringByAppendingPathComponent:file]] options:nil];
    for (AVMetadataItem *m in a.commonMetadata) {
        if ([m.commonKey isEqualToString:@"title"] && m.stringValue.length) title = m.stringValue;
        if ([m.commonKey isEqualToString:@"artist"] && m.stringValue.length) artist = m.stringValue;
        if ([m.commonKey isEqualToString:@"artwork"] && m.dataValue) art = [UIImage imageWithData:m.dataValue];
    }
    NSDictionary *d = @{@"title":title, @"artist":artist, @"art":[self thumb:art]};
    self.info[file] = d;
    return d;
}

- (UILabel *)label:(CGFloat)size color:(UIColor *)c in:(UIView *)v {
    UILabel *l = [UILabel new];
    l.font = [UIFont systemFontOfSize:size];
    l.textColor = c;
    [v addSubview:l];
    return l;
}

- (UIButton *)button:(NSString *)t size:(CGFloat)s action:(SEL)a {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:t forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:s];
    b.tintColor = [UIColor whiteColor];
    [b addTarget:self action:a forControlEvents:UIControlEventTouchUpInside];
    [self.bar addSubview:b];
    return b;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Mi música";
    self.info = [NSMutableDictionary dictionary];
    self.view.backgroundColor = RGB(14,10,28);
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];

    self.table = [UITableView new];
    self.table.backgroundColor = [UIColor clearColor];
    self.table.separatorColor = RGB(45,35,75);
    self.table.rowHeight = 76;
    self.table.tableFooterView = [UIView new];
    self.table.dataSource = self;
    self.table.delegate = self;
    [self.view addSubview:self.table];
    self.empty = [self label:20 color:RGB(160,150,190) in:self.view];
    self.empty.text = @"Sin canciones. Toca + para añadir una.";
    self.empty.textAlignment = NSTextAlignmentCenter;

    self.bar = [UIView new];
    self.bar.backgroundColor = RGB(34,22,66);
    [self.view addSubview:self.bar];
    self.cover = [UIImageView new];
    self.cover.image = [self thumb:nil];
    self.cover.layer.cornerRadius = 10;
    self.cover.clipsToBounds = YES;
    [self.bar addSubview:self.cover];
    self.name = [self label:20 color:[UIColor whiteColor] in:self.bar];
    self.name.text = @"Nada sonando";
    self.artist = [self label:14 color:RGB(170,160,200) in:self.bar];
    self.elapsed = [self label:12 color:RGB(170,160,200) in:self.bar];
    self.total = [self label:12 color:RGB(170,160,200) in:self.bar];
    self.slider = [UISlider new];
    self.slider.minimumTrackTintColor = RGB(170,90,255);
    self.slider.continuous = NO;
    [self.slider addTarget:self action:@selector(seek) forControlEvents:UIControlEventValueChanged];
    [self.bar addSubview:self.slider];
    self.prevB = [self button:@"◀\uFE0E◀\uFE0E" size:26 action:@selector(prev)];
    self.playB = [self button:@"▶\uFE0E" size:40 action:@selector(toggle)];
    self.nextB = [self button:@"▶\uFE0E▶\uFE0E" size:26 action:@selector(next)];
    self.mixB = [self button:@"Aleatorio" size:14 action:@selector(mix)];
    self.mixB.tintColor = RGB(120,110,150);
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(addURL)];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSearch target:self action:@selector(online)];

    self.player = [AVPlayer new];
    __weak MusicViewController *me = self;
    [self.player addPeriodicTimeObserverForInterval:CMTimeMake(1, 2) queue:nil usingBlock:^(CMTime t) { [me tick]; }];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(ended:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    [self reload];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height, x = 170, c = x + (w - x - 20) / 2;
    self.table.frame = CGRectMake(0, 0, w, h - 170);
    self.empty.frame = CGRectMake(0, 80, w, 30);
    self.bar.frame = CGRectMake(0, h - 170, w, 170);
    self.cover.frame = CGRectMake(20, 20, 130, 130);
    self.name.frame = CGRectMake(x, 18, w - x - 20, 26);
    self.artist.frame = CGRectMake(x, 44, w - x - 20, 20);
    self.elapsed.frame = CGRectMake(x, 75, 45, 20);
    self.slider.frame = CGRectMake(x + 50, 70, w - x - 120, 30);
    self.total.frame = CGRectMake(w - 62, 75, 45, 20);
    self.prevB.frame = CGRectMake(c - 130, 108, 70, 50);
    self.playB.frame = CGRectMake(c - 30, 105, 60, 56);
    self.nextB.frame = CGRectMake(c + 60, 108, 70, 50);
    self.mixB.frame = CGRectMake(w - 100, 113, 80, 40);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    [self becomeFirstResponder];
}

- (BOOL)canBecomeFirstResponder { return YES; }

- (void)remoteControlReceivedWithEvent:(UIEvent *)e {
    if (e.subtype == UIEventSubtypeRemoteControlNextTrack) [self next];
    else if (e.subtype == UIEventSubtypeRemoteControlPreviousTrack) [self prev];
    else [self toggle];
}

- (void)reload {
    NSArray *all = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[self docs] error:nil];
    NSArray *ext = @[@"mp3", @"m4a", @"aac", @"wav", @"aif", @"caf"];
    NSMutableArray *found = [NSMutableArray array];
    for (NSString *f in all)
        if ([ext containsObject:[[f pathExtension] lowercaseString]]) [found addObject:f];
    self.tracks = found;
    self.empty.hidden = found.count > 0;
    [self.table reloadData];
}

- (void)play:(NSString *)file {
    self.current = file;
    NSURL *u = [NSURL fileURLWithPath:[[self docs] stringByAppendingPathComponent:file]];
    [self.player replaceCurrentItemWithPlayerItem:[AVPlayerItem playerItemWithURL:u]];
    [self.player play];
    NSDictionary *d = [self meta:file];
    self.name.text = d[@"title"];
    self.artist.text = d[@"artist"];
    self.cover.image = d[@"art"];
    [self.playB setTitle:@"❚❚\uFE0E" forState:UIControlStateNormal];
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = @{MPMediaItemPropertyTitle:d[@"title"], MPMediaItemPropertyArtist:d[@"artist"], MPMediaItemPropertyArtwork:[[MPMediaItemArtwork alloc] initWithImage:d[@"art"]]};
    [self.table reloadData];
}

- (void)toggle {
    if (!self.player.currentItem) {
        if (self.tracks.count) [self play:self.tracks[0]];
        return;
    }
    BOOL playing = self.player.rate > 0;
    if (playing) [self.player pause]; else [self.player play];
    [self.playB setTitle:(playing ? @"▶\uFE0E" : @"❚❚\uFE0E") forState:UIControlStateNormal];
}

- (void)step:(NSInteger)s {
    NSInteger n = self.tracks.count;
    if (!n) return;
    NSUInteger i = self.current ? [self.tracks indexOfObject:self.current] : NSNotFound;
    NSInteger j = i == NSNotFound ? 0 : ((NSInteger)i + s + n) % n;
    if (self.shuffle && n > 1) j = ((i == NSNotFound ? 0 : i) + 1 + arc4random_uniform((uint32_t)n - 1)) % n;
    [self play:self.tracks[j]];
}
- (void)next { [self step:1]; }
- (void)ended:(NSNotification *)n {
    if (n.object != self.player.currentItem) return;
    if (self.current) [self next];
    else {
        [self.player seekToTime:kCMTimeZero];
        [self.playB setTitle:@"▶\uFE0E" forState:UIControlStateNormal];
    }
}

- (void)online {
    OnlineViewController *o = [OnlineViewController new];
    __weak MusicViewController *me = self;
    o.onPlay = ^(NSURL *url, NSString *title, NSString *artist) { [me stream:url title:title artist:artist]; };
    o.onDownload = ^(NSURL *url, NSString *name, void (^done)(NSString *)) { [me download:url name:name done:done]; };
    [self.navigationController pushViewController:o animated:YES];
}

- (void)stream:(NSURL *)url title:(NSString *)title artist:(NSString *)artist {
    self.current = nil;
    [self.player replaceCurrentItemWithPlayerItem:[AVPlayerItem playerItemWithURL:url]];
    [self.player play];
    self.name.text = title;
    self.artist.text = artist;
    self.cover.image = [self thumb:nil];
    self.slider.value = 0;
    self.elapsed.text = self.total.text = @"";
    [self.playB setTitle:@"❚❚\uFE0E" forState:UIControlStateNormal];
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = @{MPMediaItemPropertyTitle:title, MPMediaItemPropertyArtist:artist};
    [self.table reloadData];
}
- (void)prev { [self step:-1]; }

- (void)mix {
    self.shuffle = !self.shuffle;
    self.mixB.tintColor = self.shuffle ? RGB(190,120,255) : RGB(120,110,150);
}

- (NSString *)time:(double)s {
    return [NSString stringWithFormat:@"%d:%02d", (int)s / 60, (int)s % 60];
}

- (void)tick {
    double d = CMTimeGetSeconds(self.player.currentItem.duration), t = CMTimeGetSeconds(self.player.currentTime);
    if (!isfinite(d) || d <= 0 || self.slider.tracking) return;
    self.slider.maximumValue = d;
    self.slider.value = t;
    self.elapsed.text = [self time:t];
    self.total.text = [self time:d];
}

- (void)seek {
    [self.player seekToTime:CMTimeMakeWithSeconds(self.slider.value, 600)];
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
    [self download:url name:[url lastPathComponent] done:^(NSString *error) {
        self.title = error ? @"Error al descargar" : @"Mi música";
    }];
}

- (void)download:(NSURL *)url name:(NSString *)name done:(void (^)(NSString *))done {
    NSString *dest = [[self docs] stringByAppendingPathComponent:name];
    [[[NSURLSession sharedSession] downloadTaskWithURL:url completionHandler:^(NSURL *tmp, NSURLResponse *r, NSError *e) {
        NSString *error = e.localizedDescription;
        if (!error && [(NSHTTPURLResponse *)r statusCode] != 200) error = @"El servidor rechazó la descarga";
        if (!error) {
            [[NSFileManager defaultManager] removeItemAtPath:dest error:nil];
            if (![[NSFileManager defaultManager] moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:dest] error:nil]) error = @"No se pudo guardar";
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [self.info removeObjectForKey:name];
            [self reload];
            done(error);
        });
    }] resume];
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.tracks.count; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"c"];
    if (!c) c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"];
    NSString *f = self.tracks[p.row];
    NSDictionary *d = [self meta:f];
    c.backgroundColor = [UIColor clearColor];
    c.imageView.image = d[@"art"];
    c.textLabel.text = d[@"title"];
    c.textLabel.textColor = [f isEqualToString:self.current] ? RGB(190,120,255) : [UIColor whiteColor];
    c.detailTextLabel.text = d[@"artist"];
    c.detailTextLabel.textColor = RGB(150,140,180);
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    [self play:self.tracks[p.row]];
}

- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)p {
    [[NSFileManager defaultManager] removeItemAtPath:[[self docs] stringByAppendingPathComponent:self.tracks[p.row]] error:nil];
    [self reload];
}
@end
