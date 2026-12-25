#import "MusicViewController.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <CoreMedia/CoreMedia.h>
#import <WebKit/WebKit.h>
#ifndef YT_KEY
#define YT_KEY ""
#endif
#define RGB(r,g,b) [UIColor colorWithRed:r/255.0 green:g/255.0 blue:b/255.0 alpha:1]
enum { HOME, TRACKS, LIBRARY };

static UILabel *Label(CGFloat size, BOOL bold, UIView *v) {
    UILabel *l = [UILabel new];
    l.font = bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
    l.textColor = bold ? [UIColor whiteColor] : RGB(170,170,170);
    [v addSubview:l];
    return l;
}

@interface Card : UICollectionViewCell
@property (nonatomic, strong) UIImageView *art;
@property (nonatomic, strong) UILabel *title, *sub;
@property (nonatomic, strong) UIButton *dl;
@property (nonatomic, strong) NSString *key;
@end
@implementation Card
- (instancetype)initWithFrame:(CGRect)f {
    self = [super initWithFrame:f];
    _art = [UIImageView new];
    _art.contentMode = UIViewContentModeScaleAspectFill;
    _art.clipsToBounds = YES;
    _art.layer.cornerRadius = 6;
    [self.contentView addSubview:_art];
    _title = Label(16, YES, self.contentView);
    _sub = Label(13, NO, self.contentView);
    _dl = [UIButton buttonWithType:UIButtonTypeSystem];
    [_dl setTitle:@"⤓" forState:UIControlStateNormal];
    _dl.titleLabel.font = [UIFont systemFontOfSize:30];
    _dl.tintColor = [UIColor whiteColor];
    [self.contentView addSubview:_dl];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (h > 90) {
        _art.frame = CGRectMake(0, 0, w, w);
        _title.frame = CGRectMake(0, w + 6, w, 20);
        _sub.frame = CGRectMake(0, w + 27, w, 18);
    } else {
        _art.frame = CGRectMake(0, 4, h - 8, h - 8);
        _title.frame = CGRectMake(h + 6, 13, w - h - 62, 20);
        _sub.frame = CGRectMake(h + 6, 36, w - h - 62, 18);
        _dl.frame = CGRectMake(w - 50, 10, 50, h - 20);
    }
}
@end

@interface MusicViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UISearchBarDelegate, WKScriptMessageHandler>
@property (nonatomic, strong) WKWebView *web;
@property (nonatomic, strong) UIButton *keyB;
@property (nonatomic, strong) NSString *videoID;
@property (nonatomic) BOOL ytPlaying, ytReady;
@property (nonatomic) double ytTime, ytDuration;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) UICollectionView *grid;
@property (nonatomic, strong) UISearchBar *search;
@property (nonatomic, strong) UIScrollView *chips;
@property (nonatomic, strong) UILabel *head, *status, *miniName, *miniArtist, *name, *artist, *elapsed, *total;
@property (nonatomic, strong) UIButton *back, *homeB, *libB, *miniPlay, *playB, *prevB, *nextB, *mixB, *saveB, *closeB;
@property (nonatomic, strong) UIView *mini, *full;
@property (nonatomic, strong) UIImageView *miniArt, *cover;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, strong) NSArray *items, *albums, *queue;
@property (nonatomic, strong) NSCache *images;
@property (nonatomic) NSInteger mode, index, request, failures;
@property (nonatomic) BOOL shuffle;
@end

@implementation MusicViewController

- (NSString *)docs {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
}
- (NSString *)text:(id)v {
    if ([v isKindOfClass:[NSArray class]]) v = [v firstObject];
    return [v isKindOfClass:[NSString class]] ? v : @"";
}
- (UIButton *)button:(NSString *)t size:(CGFloat)s action:(SEL)a in:(UIView *)v {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:t forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:s];
    b.tintColor = [UIColor whiteColor];
    [b addTarget:self action:a forControlEvents:UIControlEventTouchUpInside];
    [v addSubview:b];
    return b;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = RGB(3,3,3);
    self.images = [NSCache new];
    self.head = Label(26, YES, self.view);
    self.back = [self button:@"‹" size:40 action:@selector(goBack) in:self.view];
    self.search = [UISearchBar new];
    self.search.barStyle = UIBarStyleBlack;
    self.search.searchBarStyle = UISearchBarStyleMinimal;
    self.search.keyboardAppearance = UIKeyboardAppearanceDark;
    self.search.placeholder = @"Buscar canciones o artistas";
    self.search.delegate = self;
    [self.view addSubview:self.search];
    self.chips = [UIScrollView new];
    self.chips.showsHorizontalScrollIndicator = NO;
    [self.view addSubview:self.chips];
    CGFloat x = 16;
    for (NSString *g in @[@"Cumbia", @"Salsa", @"Bachata", @"Reggaeton", @"Rock", @"Pop", @"Ranchera", @"Lofi", @"Electronic"]) {
        UIButton *b = [self button:g size:15 action:@selector(chip:) in:self.chips];
        b.backgroundColor = RGB(38,38,38);
        b.layer.cornerRadius = 8;
        b.frame = CGRectMake(x, 4, 105, 36);
        x += 115;
    }
    self.chips.contentSize = CGSizeMake(x, 44);
    UICollectionViewFlowLayout *l = [UICollectionViewFlowLayout new];
    l.sectionInset = UIEdgeInsetsMake(10, 16, 16, 16);
    l.minimumInteritemSpacing = 14;
    l.minimumLineSpacing = 14;
    self.grid = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:l];
    self.grid.backgroundColor = [UIColor clearColor];
    self.grid.alwaysBounceVertical = YES;
    self.grid.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.grid.dataSource = self;
    self.grid.delegate = self;
    [self.grid registerClass:[Card class] forCellWithReuseIdentifier:@"c"];
    [self.grid addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)]];
    [self.view addSubview:self.grid];
    self.status = Label(15, NO, self.view);
    self.status.textAlignment = NSTextAlignmentCenter;
    self.homeB = [self button:@"Inicio" size:16 action:@selector(home) in:self.view];
    self.libB = [self button:@"Biblioteca" size:16 action:@selector(library) in:self.view];

    self.mini = [UIView new];
    self.mini.backgroundColor = RGB(33,33,33);
    [self.view addSubview:self.mini];
    [self.mini addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openPlayer)]];
    self.miniArt = [UIImageView new];
    [self.mini addSubview:self.miniArt];
    self.miniName = Label(16, YES, self.mini);
    self.miniArtist = Label(13, NO, self.mini);
    self.miniPlay = [self button:@"▶\uFE0E" size:26 action:@selector(toggle) in:self.mini];
    self.mini.hidden = YES;

    self.full = [UIView new];
    self.full.backgroundColor = RGB(18,18,18);
    self.full.hidden = YES;
    [self.view addSubview:self.full];
    self.closeB = [self button:@"Cerrar" size:17 action:@selector(closePlayer) in:self.full];
    self.cover = [UIImageView new];
    self.cover.contentMode = UIViewContentModeScaleAspectFill;
    self.cover.clipsToBounds = YES;
    self.cover.layer.cornerRadius = 12;
    [self.full addSubview:self.cover];
    self.name = Label(24, YES, self.full);
    self.artist = Label(17, NO, self.full);
    self.elapsed = Label(12, NO, self.full);
    self.total = Label(12, NO, self.full);
    self.total.textAlignment = NSTextAlignmentRight;
    self.slider = [UISlider new];
    self.slider.minimumTrackTintColor = [UIColor whiteColor];
    self.slider.continuous = NO;
    [self.slider addTarget:self action:@selector(seek) forControlEvents:UIControlEventValueChanged];
    [self.full addSubview:self.slider];
    self.prevB = [self button:@"◀\uFE0E◀\uFE0E" size:28 action:@selector(prev) in:self.full];
    self.playB = [self button:@"▶\uFE0E" size:34 action:@selector(toggle) in:self.full];
    self.playB.backgroundColor = [UIColor whiteColor];
    self.playB.tintColor = [UIColor blackColor];
    self.playB.layer.cornerRadius = 38;
    self.nextB = [self button:@"▶\uFE0E▶\uFE0E" size:28 action:@selector(next) in:self.full];
    self.mixB = [self button:@"Aleatorio" size:15 action:@selector(mix) in:self.full];
    self.mixB.tintColor = RGB(120,120,120);
    self.saveB = [self button:@"⤓ Descargar" size:17 action:@selector(saveCurrent) in:self.full];

    WKWebViewConfiguration *cfg = [WKWebViewConfiguration new];
    cfg.allowsInlineMediaPlayback = YES;
    cfg.requiresUserActionForMediaPlayback = NO;
    [cfg.userContentController addScriptMessageHandler:self name:@"yt"];
    self.web = [[WKWebView alloc] initWithFrame:CGRectZero configuration:cfg];
    self.web.opaque = NO;
    self.web.backgroundColor = [UIColor blackColor];
    self.web.scrollView.scrollEnabled = NO;
    self.web.hidden = YES;
    [self.full addSubview:self.web];
    self.keyB = [self button:@"YouTube" size:15 action:@selector(askKey) in:self.view];

    [self setupAudio];
    [self home];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    BOOL inside = self.mode == TRACKS;
    self.back.hidden = !inside;
    self.back.frame = CGRectMake(6, 24, 44, 44);
    self.head.frame = CGRectMake(inside ? 54 : 16, 28, w - 70, 36);
    self.keyB.hidden = self.mode != HOME;
    self.keyB.frame = CGRectMake(w - 100, 26, 90, 40);
    self.search.hidden = self.chips.hidden = self.mode != HOME;
    self.search.frame = CGRectMake(8, 68, w - 16, 44);
    self.chips.frame = CGRectMake(0, 116, w, 44);
    CGFloat top = self.mode == HOME ? 166 : 74, bottom = h - 56 - (self.mini.hidden ? 0 : 66);
    self.grid.frame = CGRectMake(0, top, w, bottom - top);
    self.status.frame = CGRectMake(10, top, w - 20, 24);
    self.mini.frame = CGRectMake(0, bottom, w, 66);
    self.miniArt.frame = CGRectMake(10, 8, 50, 50);
    self.miniName.frame = CGRectMake(72, 12, w - 150, 22);
    self.miniArtist.frame = CGRectMake(72, 35, w - 150, 18);
    self.miniPlay.frame = CGRectMake(w - 66, 8, 50, 50);
    self.homeB.frame = CGRectMake(0, h - 56, w / 2, 56);
    self.libB.frame = CGRectMake(w / 2, h - 56, w / 2, 56);

    self.full.frame = self.view.bounds;
    CGFloat s = MIN(w - 80, h - 330), x = (w - s) / 2, y = 70 + s;
    self.closeB.frame = CGRectMake(10, 26, 80, 40);
    self.cover.frame = CGRectMake(x, 70, s, s);
    CGFloat vw = w - 40, vh = MIN(vw * 9 / 16, s);
    vw = vh * 16 / 9;
    self.web.frame = CGRectMake((w - vw) / 2, 70 + (s - vh) / 2, vw, vh);
    self.name.frame = CGRectMake(x, y + 18, s, 30);
    self.artist.frame = CGRectMake(x, y + 50, s, 22);
    self.slider.frame = CGRectMake(x, y + 82, s, 30);
    self.elapsed.frame = CGRectMake(x, y + 112, 60, 16);
    self.total.frame = CGRectMake(x + s - 60, y + 112, 60, 16);
    self.prevB.frame = CGRectMake(w / 2 - 150, y + 137, 80, 60);
    self.playB.frame = CGRectMake(w / 2 - 38, y + 129, 76, 76);
    self.nextB.frame = CGRectMake(w / 2 + 70, y + 137, 80, 60);
    self.mixB.frame = CGRectMake(x, y + 215, 100, 40);
    self.saveB.frame = CGRectMake(x + s - 140, y + 215, 140, 40);
    [self.grid.collectionViewLayout invalidateLayout];
}

- (void)show:(NSArray *)items mode:(NSInteger)m title:(NSString *)t {
    self.items = items;
    self.mode = m;
    self.head.text = t;
    self.status.text = items.count ? @"" : (m == LIBRARY ? @"Todavía no tienes descargas" : @"");
    [self.grid reloadData];
    [self.view setNeedsLayout];
    [self.view layoutIfNeeded];
    self.grid.contentOffset = CGPointZero;
}

- (void)home {
    self.request++;
    if (self.albums) [self show:self.albums mode:HOME title:@"▶ Music"];
    else {
        [self show:@[] mode:HOME title:@"▶ Music"];
        [self find:@"musica latina"];
    }
}
- (void)goBack { [self home]; }
- (void)chip:(UIButton *)b { [self find:[b titleForState:UIControlStateNormal]]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)s {
    [s resignFirstResponder];
    [self find:s.text];
}

- (void)json:(NSURL *)url then:(void (^)(NSDictionary *))block {
    NSInteger n = ++self.request;
    self.status.text = @"Cargando...";
    [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        id j = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (n != self.request) return;
            if ([j isKindOfClass:[NSDictionary class]]) block(j);
            else self.status.text = @"Sin conexión. Intenta de nuevo.";
        });
    }] resume];
}

- (void)find:(NSString *)text {
    NSString *q = [[text componentsSeparatedByCharactersInSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]] componentsJoinedByString:@" "];
    q = [q stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (!q.length) return;
    NSString *apiKey = @YT_KEY.length ? @YT_KEY : [[NSUserDefaults standardUserDefaults] stringForKey:@"ytKey"];
    if (apiKey.length) { [self findYouTube:text key:apiKey]; return; }
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://archive.org/advancedsearch.php"];
    c.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"q" value:[NSString stringWithFormat:@"(%@) AND mediatype:(audio) AND format:(MP3) AND NOT collection:(podcasts OR podcasts_mirror OR radioprograms OR librivoxaudio OR audio_religion) AND NOT subject:(podcast) AND NOT access-restricted-item:true", q]],
        [NSURLQueryItem queryItemWithName:@"fl[]" value:@"identifier,title,creator"],
        [NSURLQueryItem queryItemWithName:@"sort[]" value:@"downloads desc"],
        [NSURLQueryItem queryItemWithName:@"rows" value:@"60"],
        [NSURLQueryItem queryItemWithName:@"output" value:@"json"]];
    [self show:@[] mode:HOME title:@"▶ Music"];
    [self json:c.URL then:^(NSDictionary *j) {
        NSMutableArray *a = [NSMutableArray array];
        for (NSDictionary *d in j[@"response"][@"docs"]) {
            NSString *i = [self text:d[@"identifier"]];
            [a addObject:@{@"id":i, @"title":[self text:d[@"title"]], @"artist":[self text:d[@"creator"]], @"art":[@"https://archive.org/services/img/" stringByAppendingString:i]}];
        }
        self.albums = a;
        [self show:a mode:HOME title:@"▶ Music"];
        if (!a.count) self.status.text = @"Sin resultados";
    }];
}

- (void)askKey {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Clave de YouTube Data API" message:@"Pega tu clave. Déjala vacía para usar Internet Archive." preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.text = [[NSUserDefaults standardUserDefaults] stringForKey:@"ytKey"]; }];
    __weak UIAlertController *wa = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Guardar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *k = [[wa.textFields.firstObject text] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [[NSUserDefaults standardUserDefaults] setObject:k forKey:@"ytKey"];
        self.albums = nil;
        [self home];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (NSString *)plain:(NSString *)t {
    for (NSArray *p in @[@[@"&#39;", @"'"], @[@"&quot;", @"\""], @[@"&amp;", @"&"]])
        t = [t stringByReplacingOccurrencesOfString:p[0] withString:p[1]];
    return t;
}

- (void)findYouTube:(NSString *)text key:(NSString *)key {
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://www.googleapis.com/youtube/v3/search"];
    NSDictionary *params = @{@"part":@"snippet", @"type":@"video", @"videoCategoryId":@"10", @"videoEmbeddable":@"true", @"videoSyndicated":@"true", @"maxResults":@"50", @"q":text, @"key":key};
    NSMutableArray *q = [NSMutableArray array];
    for (NSString *k in params) [q addObject:[NSURLQueryItem queryItemWithName:k value:params[k]]];
    c.queryItems = q;
    [self show:@[] mode:HOME title:@"▶ Music"];
    [self json:c.URL then:^(NSDictionary *j) {
        if (j[@"error"]) { self.status.text = @"YouTube rechazó la búsqueda"; NSString *m = [NSString stringWithFormat:@"%@ | Clave %@, largo %lu", j[@"error"][@"message"], @YT_KEY.length ? @"integrada" : @"escrita a mano", (unsigned long)key.length]; UIAlertController *al = [UIAlertController alertControllerWithTitle:@"Motivo de YouTube" message:m preferredStyle:UIAlertControllerStyleAlert]; [al addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:al animated:YES completion:nil]; return; }
        NSMutableArray *a = [NSMutableArray array];
        for (NSDictionary *d in j[@"items"]) {
            NSString *v = [self text:d[@"id"][@"videoId"]];
            if (!v.length) continue;
            NSDictionary *n = d[@"snippet"];
            [a addObject:@{@"video":v, @"title":[self plain:[self text:n[@"title"]]], @"artist":[self plain:[self text:n[@"channelTitle"]]], @"art":[self text:n[@"thumbnails"][@"high"][@"url"]]}];
        }
        self.albums = a;
        [self show:a mode:HOME title:@"▶ Music"];
        if (!a.count) self.status.text = @"Sin resultados";
    }];
}

- (void)loadVideo:(NSString *)v {
    self.videoID = v;
    self.ytReady = self.ytPlaying = NO;
    self.ytTime = self.ytDuration = 0;
    NSString *html = [NSString stringWithFormat:@"<meta name='viewport' content='width=device-width,initial-scale=1'><style>html,body,#p{margin:0;width:100%%;height:100%%;background:#000}</style><div id='p'></div><script>var id='%@',p;function send(k,a,b){window.webkit.messageHandlers.yt.postMessage([id,k,a||0,b||0])}"
        "function onYouTubeIframeAPIReady(){p=new YT.Player('p',{videoId:id,width:'100%%',height:'100%%',playerVars:{playsinline:1,autoplay:1,rel:0,origin:'https://com.musicios.player'},events:{onReady:function(){send('ready');p.playVideo();setInterval(function(){send('time',p.getCurrentTime(),p.getDuration())},500)},onStateChange:function(e){send('state',e.data)},onError:function(e){send('error',e.data)}}})}"
        "</script><script src='https://www.youtube.com/iframe_api'></script>", v];
    [self.web loadHTMLString:html baseURL:[NSURL URLWithString:@"https://com.musicios.player"]];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if ([self.videoID isEqualToString:v] && !self.ytReady) self.artist.text = @"YouTube no cargó en este dispositivo";
    });
}
- (void)js:(NSString *)code { [self.web evaluateJavaScript:code completionHandler:nil]; }
- (BOOL)isPlaying { return self.videoID ? self.ytPlaying : self.player.rate > 0; }

- (void)userContentController:(WKUserContentController *)u didReceiveScriptMessage:(WKScriptMessage *)m {
    NSArray *a = m.body;
    if (![a[0] isEqual:self.videoID]) return;
    NSString *k = a[1];
    if ([k isEqualToString:@"ready"]) { self.ytReady = YES; self.failures = 0; }
    else if ([k isEqualToString:@"time"]) {
        self.ytTime = [a[2] doubleValue];
        self.ytDuration = [a[3] doubleValue];
        if (self.ytDuration <= 0 || self.slider.tracking) return;
        self.slider.maximumValue = self.ytDuration;
        self.slider.value = self.ytTime;
        self.elapsed.text = [self time:self.ytTime];
        self.total.text = [self time:self.ytDuration];
    } else if ([k isEqualToString:@"state"]) {
        NSInteger st = [a[2] integerValue];
        if (st == 0) [self next];
        else if (st == 1 || st == 2) { self.ytPlaying = st == 1; [self refresh:self.ytPlaying]; }
    } else if ([k isEqualToString:@"error"] && ++self.failures < 4) [self next];
}

- (void)openAlbum:(NSDictionary *)album {
    [self show:@[] mode:TRACKS title:album[@"title"]];
    [self json:[NSURL URLWithString:[@"https://archive.org/metadata/" stringByAppendingString:album[@"id"]]] then:^(NSDictionary *j) {
        NSMutableArray *a = [NSMutableArray array];
        for (NSDictionary *f in j[@"files"]) {
            NSString *n = [self text:f[@"name"]];
            if (![[n lowercaseString] hasSuffix:@".mp3"] || [[self text:f[@"private"]] isEqualToString:@"true"]) continue;
            NSString *t = [self text:f[@"title"]];
            if (!t.length) t = [[n lastPathComponent] stringByDeletingPathExtension];
            NSString *path = [n stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
            NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"https://archive.org/download/%@/%@", album[@"id"], path]];
            if (!u) continue;
            [a addObject:@{@"title":t, @"artist":album[@"artist"], @"art":album[@"art"], @"url":u}];
        }
        [self show:a mode:TRACKS title:album[@"title"]];
        if (!a.count) self.status.text = @"No hay canciones disponibles aquí";
    }];
}

- (void)library {
    self.request++;
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[self docs] error:nil]) {
        if (![@[@"mp3", @"m4a", @"aac", @"wav", @"aif", @"caf"] containsObject:[[f pathExtension] lowercaseString]]) continue;
        NSString *path = [[self docs] stringByAppendingPathComponent:f];
        [a addObject:@{@"title":[f stringByDeletingPathExtension], @"artist":@"Descargada", @"url":[NSURL fileURLWithPath:path], @"art":[path stringByAppendingString:@".jpg"]}];
    }
    [self show:a mode:LIBRARY title:@"Biblioteca"];
}

- (void)image:(NSString *)key then:(void (^)(UIImage *))block {
    UIImage *img = [self.images objectForKey:key];
    if (!img && ![key hasPrefix:@"http"]) img = [UIImage imageWithContentsOfFile:key];
    if (img || ![key hasPrefix:@"http"]) { block(img); return; }
    block(nil);
    [[[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:key] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        UIImage *i = d ? [UIImage imageWithData:d] : nil;
        if (!i) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [self.images setObject:i forKey:key];
            block(i);
        });
    }] resume];
}

- (NSInteger)collectionView:(UICollectionView *)v numberOfItemsInSection:(NSInteger)s { return self.items.count; }
- (CGSize)collectionView:(UICollectionView *)v layout:(UICollectionViewLayout *)l sizeForItemAtIndexPath:(NSIndexPath *)p {
    CGFloat w = v.bounds.size.width - 32;
    if (self.mode != HOME) return CGSizeMake(w, 68);
    NSInteger n = w > 900 ? 5 : (w > 700 ? 4 : 3);
    CGFloat c = floor((w - 14 * (n - 1)) / n);
    return CGSizeMake(c, c + 48);
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)v cellForItemAtIndexPath:(NSIndexPath *)p {
    Card *c = [v dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:p];
    if (p.item >= self.items.count) return c;
    NSDictionary *d = self.items[p.item];
    c.title.text = d[@"title"];
    c.sub.text = d[@"artist"];
    c.dl.hidden = self.mode != TRACKS;
    c.dl.tag = p.item;
    [c.dl addTarget:self action:@selector(saveRow:) forControlEvents:UIControlEventTouchUpInside];
    NSString *key = d[@"art"];
    c.key = key;
    c.art.backgroundColor = RGB(38,38,38);
    [self image:key then:^(UIImage *i) { if ([c.key isEqualToString:key]) c.art.image = i; }];
    return c;
}
- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:(NSIndexPath *)p {
    [self.search resignFirstResponder];
    if (p.item >= self.items.count) return;
    if (self.mode == HOME && !self.items[p.item][@"video"]) { [self openAlbum:self.items[p.item]]; return; }
    self.queue = self.items;
    self.failures = 0;
    [self playAt:p.item];
}

- (void)saveRow:(UIButton *)b { if (b.tag < self.items.count) [self save:self.items[b.tag]]; }
- (void)saveCurrent { if (self.queue.count) [self save:self.queue[self.index]]; }
- (void)save:(NSDictionary *)t {
    if (!t[@"url"] || [t[@"url"] isFileURL]) return;
    NSString *safe = [[t[@"title"] componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/\\:"]] componentsJoinedByString:@"-"];
    if (safe.length > 80) safe = [safe substringToIndex:80];
    NSString *dest = [[self docs] stringByAppendingPathComponent:[safe stringByAppendingString:@".mp3"]];
    UIImage *art = [self.images objectForKey:t[@"art"]];
    self.status.text = @"Descargando...";
    [self.saveB setTitle:@"Descargando..." forState:UIControlStateNormal];
    [[[NSURLSession sharedSession] downloadTaskWithURL:t[@"url"] completionHandler:^(NSURL *tmp, NSURLResponse *r, NSError *e) {
        BOOL ok = tmp && !e && [(NSHTTPURLResponse *)r statusCode] == 200;
        if (ok) {
            [[NSFileManager defaultManager] removeItemAtPath:dest error:nil];
            ok = [[NSFileManager defaultManager] moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:dest] error:nil];
            if (ok && art) [UIImageJPEGRepresentation(art, 0.8) writeToFile:[dest stringByAppendingString:@".jpg"] atomically:YES];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.status.text = ok ? @"Guardada en Biblioteca" : @"No se pudo descargar";
            [self.saveB setTitle:(ok ? @"✓ Guardada" : @"Reintentar") forState:UIControlStateNormal];
            if (ok && self.mode == LIBRARY) [self library];
        });
    }] resume];
}

- (void)hold:(UILongPressGestureRecognizer *)g {
    NSIndexPath *p = [self.grid indexPathForItemAtPoint:[g locationInView:self.grid]];
    if (g.state != UIGestureRecognizerStateBegan || self.mode != LIBRARY || !p) return;
    NSDictionary *t = self.items[p.item];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t[@"title"] message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Borrar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [[NSFileManager defaultManager] removeItemAtURL:t[@"url"] error:nil];
        [[NSFileManager defaultManager] removeItemAtPath:t[@"art"] error:nil];
        [self library];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)setupAudio {
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    self.player = [AVPlayer new];
    __weak MusicViewController *me = self;
    [self.player addPeriodicTimeObserverForInterval:CMTimeMake(1, 2) queue:nil usingBlock:^(CMTime t) { [me tick]; }];
    [self.player addObserver:self forKeyPath:@"currentItem.status" options:0 context:NULL];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(ended:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    MPRemoteCommandCenter *r = [MPRemoteCommandCenter sharedCommandCenter];
    [r.playCommand addTarget:self action:@selector(remotePlay)];
    [r.pauseCommand addTarget:self action:@selector(remotePause)];
    [r.togglePlayPauseCommand addTarget:self action:@selector(remoteToggle)];
    [r.nextTrackCommand addTarget:self action:@selector(remoteNext)];
    [r.previousTrackCommand addTarget:self action:@selector(remotePrev)];
}
- (MPRemoteCommandHandlerStatus)remotePlay { if (self.videoID) [self js:@"p.playVideo()"]; else [self.player play]; [self refresh:YES]; return MPRemoteCommandHandlerStatusSuccess; }
- (MPRemoteCommandHandlerStatus)remotePause { if (self.videoID) [self js:@"p.pauseVideo()"]; else [self.player pause]; [self refresh:NO]; return MPRemoteCommandHandlerStatusSuccess; }
- (MPRemoteCommandHandlerStatus)remoteToggle { [self toggle]; return MPRemoteCommandHandlerStatusSuccess; }
- (MPRemoteCommandHandlerStatus)remoteNext { [self next]; return MPRemoteCommandHandlerStatusSuccess; }
- (MPRemoteCommandHandlerStatus)remotePrev { [self prev]; return MPRemoteCommandHandlerStatusSuccess; }

- (void)playAt:(NSInteger)i {
    self.index = i;
    NSDictionary *t = self.queue[i];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    NSString *video = t[@"video"];
    self.web.hidden = !video;
    self.cover.hidden = self.saveB.hidden = video != nil;
    if (video) {
        [self.player pause];
        [self.player replaceCurrentItemWithPlayerItem:nil];
        self.full.hidden = NO;
        [self loadVideo:video];
    } else {
        self.videoID = nil;
        [self.web loadHTMLString:@"" baseURL:nil];
        [self.player replaceCurrentItemWithPlayerItem:[AVPlayerItem playerItemWithURL:t[@"url"]]];
        [self.player play];
    }
    self.cover.image = self.miniArt.image = nil;
    self.name.text = self.miniName.text = t[@"title"];
    self.artist.text = self.miniArtist.text = t[@"artist"];
    self.elapsed.text = self.total.text = @"";
    self.slider.value = 0;
    [self.saveB setTitle:([t[@"url"] isFileURL] ? @"✓ Guardada" : @"⤓ Descargar") forState:UIControlStateNormal];
    self.mini.hidden = NO;
    [self.view setNeedsLayout];
    NSString *key = t[@"art"];
    [self image:key then:^(UIImage *img) {
        if (self.index != i || ![self.queue[i][@"art"] isEqualToString:key]) return;
        self.cover.image = self.miniArt.image = img;
        [self refresh:[self isPlaying]];
    }];
    [self refresh:!video];
}

- (void)refresh:(BOOL)playing {
    NSString *icon = playing ? @"❚❚\uFE0E" : @"▶\uFE0E";
    [self.playB setTitle:icon forState:UIControlStateNormal];
    [self.miniPlay setTitle:icon forState:UIControlStateNormal];
    if (!self.queue.count) return;
    NSMutableDictionary *n = [@{MPMediaItemPropertyTitle:self.queue[self.index][@"title"], MPMediaItemPropertyArtist:self.queue[self.index][@"artist"], MPNowPlayingInfoPropertyPlaybackRate:@(playing ? 1 : 0)} mutableCopy];
    double d = CMTimeGetSeconds(self.player.currentItem.duration), t = CMTimeGetSeconds(self.player.currentTime);
    if (isfinite(d) && d > 0) n[MPMediaItemPropertyPlaybackDuration] = @(d);
    if (self.videoID) { d = self.ytDuration; t = self.ytTime; if (d > 0) n[MPMediaItemPropertyPlaybackDuration] = @(d); }
    if (isfinite(t)) n[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(t);
    if (self.cover.image) n[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithImage:self.cover.image];
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = n;
}

- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)x {
    dispatch_async(dispatch_get_main_queue(), ^{
        AVPlayerItemStatus s = self.player.currentItem.status;
        if (s == AVPlayerItemStatusReadyToPlay) { self.failures = 0; [self refresh:self.player.rate > 0]; }
        if (s == AVPlayerItemStatusFailed && ++self.failures < 4) [self next];
    });
}
- (void)ended:(NSNotification *)n { if (n.object == self.player.currentItem) [self next]; }
- (void)toggle {
    if (self.videoID) {
        self.full.hidden = NO;
        [self js:self.ytPlaying ? @"p.pauseVideo()" : @"p.playVideo()"];
        return;
    }
    if (!self.player.currentItem) return;
    BOOL playing = self.player.rate > 0;
    if (playing) [self.player pause]; else [self.player play];
    [self refresh:!playing];
}
- (void)step:(NSInteger)s {
    NSInteger n = self.queue.count;
    if (!n) return;
    NSInteger j = (self.index + s + n) % n;
    if (self.shuffle && n > 1) j = (self.index + 1 + arc4random_uniform((uint32_t)n - 1)) % n;
    [self playAt:j];
}
- (void)next { [self step:1]; }
- (void)prev { [self step:-1]; }
- (void)mix {
    self.shuffle = !self.shuffle;
    self.mixB.tintColor = self.shuffle ? [UIColor whiteColor] : RGB(120,120,120);
}
- (void)seek { if (self.videoID) [self js:[NSString stringWithFormat:@"p.seekTo(%f,true)", self.slider.value]]; else [self.player seekToTime:CMTimeMakeWithSeconds(self.slider.value, 600)]; }
- (void)openPlayer { self.full.hidden = NO; }
- (void)closePlayer { if (self.videoID) [self js:@"p.pauseVideo()"]; self.full.hidden = YES; }
- (NSString *)time:(double)s { return [NSString stringWithFormat:@"%d:%02d", (int)s / 60, (int)s % 60]; }
- (void)tick {
    double d = CMTimeGetSeconds(self.player.currentItem.duration), t = CMTimeGetSeconds(self.player.currentTime);
    if (!isfinite(d) || d <= 0 || self.slider.tracking) return;
    self.slider.maximumValue = d;
    self.slider.value = t;
    self.elapsed.text = [self time:t];
    self.total.text = [self time:d];
}
@end
