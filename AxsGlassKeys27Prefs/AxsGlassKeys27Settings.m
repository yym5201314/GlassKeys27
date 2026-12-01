#import "AxsGlassKeys27Style.h"

@interface PSViewController : UIViewController
@end

@interface GKSettingsPane : UITableViewController
@end

@implementation GKSettingsPane {
    GKStyle _style;
}

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Glass Keys 27";
    _style = GKRead();

}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 1 ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section == 1 ? @"透明度越高，背景越淡。调整后可以到备忘录重新唤出键盘查看。" : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (path.section == 0) {
        cell.textLabel.text = @"启用";
        UISwitch *control = [UISwitch new];
        control.on = _style.enabled;
        [control addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = control;
    } else if (path.section == 1) {
        UILabel *label = [UILabel new];
        label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        label.adjustsFontForContentSizeCategory = YES;
        UISlider *slider = [UISlider new];
        slider.tag = path.row;
        slider.accessibilityLabel = @[@"面板圆角", @"背景透明度"][path.row];
        slider.maximumValue = (float[]){40, 100}[path.row];
        slider.value = (float[]){_style.panelRadius, (1 - _style.opacity) * 100}[path.row];
        [self updateLabel:label forSlider:slider];
        label.tag = 100;
        [slider addTarget:self action:@selector(slide:) forControlEvents:UIControlEventValueChanged];
        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[label, slider]];
        stack.axis = UILayoutConstraintAxisVertical;
        stack.spacing = 4;
        stack.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:stack];
        UILayoutGuide *margins = cell.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [stack.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
            [stack.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
            [stack.topAnchor constraintEqualToAnchor:margins.topAnchor],
            [stack.bottomAnchor constraintEqualToAnchor:margins.bottomAnchor]
        ]];
    } else {
        cell.textLabel.text = @"恢复 iOS 27 风格默认值";
        cell.textLabel.textColor = UIColor.systemBlueColor;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.accessibilityTraits |= UIAccessibilityTraitButton;
    }
    return cell;
}

- (void)updateLabel:(UILabel *)label forSlider:(UISlider *)slider {
    NSString *value = [NSString stringWithFormat:@"%.0f%@", slider.value, slider.tag == 1 ? @"%" : @" pt"];
    label.text = [NSString stringWithFormat:@"%@  %@", slider.accessibilityLabel, value];
    slider.accessibilityValue = value;
}

- (void)save {
    NSDictionary *values = @{@"Enabled": @(_style.enabled), @"PanelRadius": @(_style.panelRadius),
        @"Opacity": @(_style.opacity)};
    CFPreferencesSetMultiple((__bridge CFDictionaryRef)values, NULL, GKDomain,
        kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (CFPreferencesAppSynchronize(GKDomain)) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
            GKChanged, NULL, NULL, YES);
    }
}

- (void)toggle:(UISwitch *)sender {
    _style.enabled = sender.on;
    [self save];
}

- (void)slide:(UISlider *)sender {
    sender.value = roundf(sender.value);
    if (sender.tag == 0) _style.panelRadius = sender.value;
    if (sender.tag == 1) _style.opacity = 1 - sender.value / 100.0;
    [self updateLabel:(UILabel *)[sender.superview viewWithTag:100] forSlider:sender];
    [self save];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section != 2) return;
    _style = GKDefault;
    [self save];
    [tableView reloadData];
}
@end

@interface GKSettingsController : PSViewController
@end

@implementation GKSettingsController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Glass Keys 27";
    GKSettingsPane *pane = [GKSettingsPane new];
    [self addChildViewController:pane];
    pane.view.frame = self.view.bounds;
    pane.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:pane.view];
    [pane didMoveToParentViewController:self];
}
@end
