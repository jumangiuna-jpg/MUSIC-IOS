#import "OnlineViewController.h"

@interface OnlineViewController ()
@property (nonatomic, strong) NSArray *rows;
@property (nonatomic, strong) NSString *item, *artist;
@end

@implementation OnlineViewController

- (NSString *)text:(id)v {
    if ([v isKindOfClass:[NSArray class]]) v = [v firstObject];
    return [v isKindOfClass:[NSString class]] ? v : @"";
}

- (void)viewDidLoad {
    [super viewDidLoad];
    if (self.item) {
        [self loadFiles];
        return;
    }
    self.title = @"Buscar música";
    UISearchBar *s = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    s.placeholder = @"Artista, género o canción";
    s.delegate = self;
    self.tableView.tableHeaderView = s;
}

- (void)json:(NSURL *)url then:(void (^)(NSDictionary *))block {
    self.navigationItem.prompt = @"Cargando...";
    [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        id j = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if ([j isKindOfClass:[NSDictionary class]]) {
                self.navigationItem.prompt = nil;
                block(j);
            } else {
                self.navigationItem.prompt = e ? e.localizedDescription : @"Respuesta no válida";
            }
        });
    }] resume];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)s {
    [s resignFirstResponder];
    NSString *q = [[s.text componentsSeparatedByCharactersInSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]] componentsJoinedByString:@" "];
    q = [q stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (!q.length) return;
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://archive.org/advancedsearch.php"];
    c.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"q" value:[NSString stringWithFormat:@"(%@) AND mediatype:(audio) AND format:(MP3)", q]],
        [NSURLQueryItem queryItemWithName:@"fl[]" value:@"identifier,title,creator"],
        [NSURLQueryItem queryItemWithName:@"sort[]" value:@"downloads desc"],
        [NSURLQueryItem queryItemWithName:@"rows" value:@"50"],
        [NSURLQueryItem queryItemWithName:@"output" value:@"json"]];
    [self json:c.URL then:^(NSDictionary *j) {
        self.rows = j[@"response"][@"docs"];
        if (!self.rows.count) self.navigationItem.prompt = @"Sin resultados";
        [self.tableView reloadData];
    }];
}

- (void)loadFiles {
    NSURL *u = [NSURL URLWithString:[@"https://archive.org/metadata/" stringByAppendingString:self.item]];
    [self json:u then:^(NSDictionary *j) {
        NSMutableArray *a = [NSMutableArray array];
        for (NSDictionary *f in j[@"files"])
            if ([[[self text:f[@"name"]] lowercaseString] hasSuffix:@".mp3"] && ![[self text:f[@"private"]] isEqualToString:@"true"])
                [a addObject:f];
        self.rows = a;
        if (!a.count) self.navigationItem.prompt = @"No hay MP3 disponibles";
        [self.tableView reloadData];
    }];
}

- (NSString *)songTitle:(NSDictionary *)d {
    NSString *t = [self text:d[@"title"]];
    if (t.length) return t;
    NSString *n = [self text:d[self.item ? @"name" : @"identifier"]];
    return self.item ? [[n lastPathComponent] stringByDeletingPathExtension] : n;
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.rows.count; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"o"];
    if (!c) c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"o"];
    NSDictionary *d = self.rows[p.row];
    c.textLabel.text = [self songTitle:d];
    c.detailTextLabel.text = self.item ? self.artist : [self text:d[@"creator"]];
    return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    NSDictionary *d = self.rows[p.row];
    if (!self.item) {
        OnlineViewController *next = [OnlineViewController new];
        next.item = [self text:d[@"identifier"]];
        next.artist = [self text:d[@"creator"]];
        next.title = [self songTitle:d];
        next.onPlay = self.onPlay;
        next.onDownload = self.onDownload;
        [self.navigationController pushViewController:next animated:YES];
        return;
    }
    NSString *title = [self songTitle:d];
    NSString *path = [[self text:d[@"name"]] stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"https://archive.org/download/%@/%@", self.item, path]];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Escuchar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        self.onPlay(url, title, self.artist);
        self.navigationItem.prompt = @"Reproduciendo...";
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Descargar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *safe = [[title componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/\\:"]] componentsJoinedByString:@"-"];
        if (safe.length > 80) safe = [safe substringToIndex:80];
        self.navigationItem.prompt = @"Descargando...";
        self.onDownload(url, [safe stringByAppendingPathExtension:@"mp3"], ^(NSString *error) {
            self.navigationItem.prompt = error ? error : @"Guardada en Mi música";
        });
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
@end
