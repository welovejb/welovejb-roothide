//
//  DOTheme.m
//  Dopamine
//
//  Created by tomt000 on 14/02/2024.
//

#import "DOTheme.h"
#import "UIImage+Blur.h"

@interface DOTheme ()
@property (nonatomic, retain) NSString *imageName;
@end

@implementation DOTheme

- (id)initWithDictionary: (NSDictionary *)dictionary
{
    self = [super init];
    if (self) {
        self.name = [dictionary objectForKey:@"name"];
        self.icon = [dictionary objectForKey:@"icon"];
        self.key = [dictionary objectForKey:@"key"];
        self.imageName = [dictionary objectForKey:@"image"];
        self.windowColor = [self colorFromHexString:[dictionary objectForKey:@"windowColor"]];
        self.actionMenuColor = [self colorFromHexString:[dictionary objectForKey:@"actionMenuColor"]];
        self.blur = [[dictionary objectForKey:@"blur"] floatValue];
        self.titleShadow = [[dictionary objectForKey:@"titleShadow"] boolValue];
    }
    return self;
}

- (UIColor*)colorFromHexString:(NSString*)hexString
{
    unsigned int hexInt = 0;
    NSScanner *scanner = [NSScanner scannerWithString:hexString];
    [scanner scanHexInt:&hexInt];
    return [UIColor colorWithRed:((CGFloat)((hexInt & 0xFF0000) >> 16))/255.0 green:((CGFloat)((hexInt & 0xFF00) >> 8))/255.0 blue:((CGFloat)(hexInt & 0xFF))/255.0 alpha:((CGFloat)((hexInt & 0xFF000000) >> 24))/255.0];
}

- (UIImage *)resolvedImageNamed:(NSString *)name
{
    if (name.length == 0) {
        return nil;
    }

    UIImage *image = [UIImage imageNamed:name];
    if (image) {
        return image;
    }

    // Accept legacy names with a file extension (for example Background_Blue.jpg).
    NSString *baseName = [name stringByDeletingPathExtension];
    if (![baseName isEqualToString:name]) {
        return [UIImage imageNamed:baseName];
    }
    return nil;
}

- (UIImage *)image
{
    if (_image == nil) {
        UIImage *baseImage = [self resolvedImageNamed:self.imageName];
        if (baseImage) {
            _image = [baseImage imageWithBlur:self.blur];
        }
    }
    return _image;
}

- (UIImage *)generateBootLogo
{
    UIImage *backgroundImage = [self image];
    if (!backgroundImage) {
        return nil;
    }
    CGSize canvasSize = backgroundImage.size;
    if (canvasSize.width <= 0.0 || canvasSize.height <= 0.0) {
        return nil;
    }

    UIImage *overlayImage = [UIImage imageNamed:@"DopamineLogo"];
    if (!overlayImage) {
        overlayImage = [UIImage imageNamed:@"AppIcon"];
    }

    CGSize overlaySize = CGSizeMake(350, 350);
    CGPoint overlayOrigin = CGPointMake((canvasSize.width - overlaySize.width) / 2.0,
                                        (canvasSize.height - overlaySize.height) / 2.0);

    // UIGraphicsImageRenderer is iOS 10+; the old image-context API is deprecated in iOS 17.
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = backgroundImage.scale;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:canvasSize format:format];
    UIImage *finalImage = [renderer imageWithActions:^(UIGraphicsImageRendererContext *rendererContext) {
        [backgroundImage drawInRect:CGRectMake(0, 0, canvasSize.width, canvasSize.height)];

        // Render the logo in the center of the background for the boot logo
        if (overlayImage) {
            [overlayImage drawInRect:CGRectMake(overlayOrigin.x, overlayOrigin.y, overlaySize.width, overlaySize.height)];
        }
    }];

    return finalImage;
}

@end
