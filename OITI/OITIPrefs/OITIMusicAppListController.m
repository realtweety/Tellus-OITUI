// OITIMusicAppListController -- the "Which music app should Insula open?" picker
// (Island content architecture phase 4, DESIGN-Island-Content.md section 16).
//
// The picker shows the curated three apps (Apple Music, Spotify, YouTube Music) plus a None row at the
// top, then every other installed app under a search bar so a sideloaded player -- the owner uses Muriel
// -- can be picked too. Picking a row stores its bundle id in IslandMusicAppBundleID; None clears it.
// This is plain Objective-C in the Settings process and does not use the tweak's logger.
//
// The other Settings pages are plist-driven cards (OITIBaseListController), which cannot show a
// searchable dynamic list, so this is a plain view controller with its own UITableView. It is pushed from
// the main Insula page by a PSLinkCell whose detail names this class (see oitiOpenLink: in
// OITIBaseListController.m).

#import "OITIMusicAppListController.h"
#import "OITIAppList.h"

// The three curated apps, shown first. These bundle ids are the real ones; an entry whose app is not
// installed simply has no icon and is still tappable (harmless -- the prompt will not show if the app is
// not installed).
static NSArray<NSArray<NSString *> *> *OITICuratedApps(void)
{
    return @[
        @[ @"com.apple.Music", @"Apple Music" ],
        @[ @"com.spotify.client", @"Spotify" ],
        @[ @"com.google.ios.youtubemusic", @"YouTube Music" ],
    ];
}

static BOOL OITIIsCurated(NSString *bundleID)
{
    for (NSArray<NSString *> *entry in OITICuratedApps()) {
        if ([entry[0] isEqualToString:bundleID]) return YES;
    }
    return NO;
}

@interface OITIMusicAppListController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@end

@implementation OITIMusicAppListController {
    UITableView *_table;
    UISearchBar *_searchBar;
    // Every installed app (curated included, so curated icons can be looked up), and the narrower
    // "all apps" list the table shows after curated entries and the search filter are removed.
    NSArray<OITIAppInfo *> *_allApps;
    NSArray<OITIAppInfo *> *_visibleApps;
    NSString *_searchText;
    NSString *_selectedBundleID;
}

- (void)loadView
{
    // A plain table view fills the controller; the search bar rides above it as the table header so it
    // does not fight the Settings navigation bar.
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.delegate = self;
    _table.dataSource = self;
    _table.alwaysBounceVertical = YES;

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, [UIScreen mainScreen].bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.placeholder = @"Search apps";
    _searchBar.delegate = self;
    _searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
    _searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _table.tableHeaderView = _searchBar;

    self.view = _table;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = @"Music App";
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    // Read the current selection from the same defaults key the tweak reads, so whatever was set here
    // (from Tellus or a previous visit) shows as the check.
    _selectedBundleID = [self currentMusicBundleID];
    [self reloadApps];
}

// The stored bundle id, or nil. Read directly from the prefs domain.
- (NSString *)currentMusicBundleID
{
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.wilburt.oiti.prefs"];
    return [defaults stringForKey:@"IslandMusicAppBundleID"];
}

- (void)reloadApps
{
    _allApps = OITIInstalledApps();
    [self applyFilter];
}

- (void)applyFilter
{
    // Curated entries are shown in their own section, so drop them from the "all apps" list to avoid
    // showing the same app twice; then narrow by the search text (name or bundle id).
    NSString *needle = [_searchText lowercaseString];
    NSMutableArray<OITIAppInfo *> *matches = [NSMutableArray array];
    for (OITIAppInfo *app in _allApps) {
        if (OITIIsCurated(app.bundleIdentifier)) continue;
        if (needle.length &&
            ![app.displayName.lowercaseString containsString:needle] &&
            ![app.bundleIdentifier.lowercaseString containsString:needle]) {
            continue;
        }
        [matches addObject:app];
    }
    _visibleApps = matches;
    [_table reloadData];
}

// MARK: - Search

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    _searchText = searchText;
    [self applyFilter];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar endEditing:YES];
}

// MARK: - Table

// Section 0 is the curated block (three apps plus None); section 1 is the searched "all apps" list.
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    return section == 0 ? @"Music apps" : @"All apps";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return (NSInteger)OITICuratedApps().count + 1;   // + the None row
    return (NSInteger)_visibleApps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *reuseID = @"OITIMusicAppCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuseID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuseID];
    }

    NSString *title = nil;
    UIImage *icon = nil;
    BOOL selected = NO;

    if (indexPath.section == 0) {
        NSInteger row = indexPath.row;
        if (row == (NSInteger)OITICuratedApps().count) {
            title = @"None";
            selected = (_selectedBundleID.length == 0);
        } else {
            NSArray<NSString *> *curated = OITICuratedApps()[row];
            title = curated[1];
            selected = [_selectedBundleID isEqualToString:curated[0]];
            icon = [self iconForBundleID:curated[0]];
        }
    } else {
        OITIAppInfo *app = _visibleApps[indexPath.row];
        title = app.displayName;
        icon = app.icon;
        selected = [_selectedBundleID isEqualToString:app.bundleIdentifier];
    }

    cell.textLabel.text = title;
    cell.imageView.image = icon;
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

// Look up an app's real icon from the installed list; the enumeration gives us the icon, so we do not
// load it separately. Returns nil for an app that is not installed.
- (UIImage *)iconForBundleID:(NSString *)bundleID
{
    for (OITIAppInfo *app in _allApps) {
        if ([app.bundleIdentifier isEqualToString:bundleID]) return app.icon;
    }
    return nil;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    NSString *bundleID = nil;
    if (indexPath.section == 0) {
        NSInteger row = indexPath.row;
        bundleID = (row == (NSInteger)OITICuratedApps().count) ? @"" : OITICuratedApps()[row][0];
    } else if (indexPath.row < (NSInteger)_visibleApps.count) {
        bundleID = _visibleApps[indexPath.row].bundleIdentifier;
    }
    if (!bundleID) return;

    [_searchBar endEditing:YES];
    [self selectBundleID:bundleID];
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

- (void)selectBundleID:(NSString *)bundleID
{
    _selectedBundleID = bundleID;
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.wilburt.oiti.prefs"];
    if (bundleID.length == 0) {
        [defaults removeObjectForKey:@"IslandMusicAppBundleID"];
    } else {
        [defaults setObject:bundleID forKey:@"IslandMusicAppBundleID"];
    }
    [defaults synchronize];
    [_table reloadData];
}

@end
