// Turns the frames the game leaves in Documents/share into a video and opens the
// share sheet. The game writes go.json last; this writes `done` when the sheet is up.
// Built into ios/plugins/share/IguanaShare.a by the TestFlight workflow.
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>

static dispatch_source_t watch;
static BOOL working = NO;

static NSURL *folder() {
	return [[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"share" isDirectory:YES];
}
static void finished() {
	[NSData.data writeToURL:[folder() URLByAppendingPathComponent:@"done"] atomically:YES]; working = NO;
}

static UIViewController *front() {
	for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
		if (![s isKindOfClass:UIWindowScene.class]) continue;
		for (UIWindow *w in ((UIWindowScene *)s).windows) {
			if (!w.isKeyWindow) continue;
			UIViewController *c = w.rootViewController;
			while (c.presentedViewController) c = c.presentedViewController;
			return c;
		}
	}
	UIViewController *c = UIApplication.sharedApplication.delegate.window.rootViewController;
	while (c.presentedViewController) c = c.presentedViewController;
	return c;
}

static void present(NSURL *film) {
	dispatch_async(dispatch_get_main_queue(), ^{
		UIViewController *c = front();
		if (c && film) {
			UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:@[film] applicationActivities:nil];
			a.popoverPresentationController.sourceView = c.view;      // an iPad needs somewhere to hang it
			a.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(c.view.bounds), CGRectGetMidY(c.view.bounds), 1, 1);
			a.popoverPresentationController.permittedArrowDirections = 0;
			[c presentViewController:a animated:YES completion:nil];
		}
		finished();
	});
}

static void addSound(NSURL *silent, NSURL *sound, NSURL *out) {
	AVURLAsset *v = [AVURLAsset assetWithURL:silent], *s = [AVURLAsset assetWithURL:sound];
	AVAssetTrack *vt = [v tracksWithMediaType:AVMediaTypeVideo].firstObject, *st = [s tracksWithMediaType:AVMediaTypeAudio].firstObject;
	if (!vt || !st) { present(silent); return; }
	AVMutableComposition *mix = [AVMutableComposition composition];
	AVMutableCompositionTrack *mv = [mix addMutableTrackWithMediaType:AVMediaTypeVideo preferredTrackID:kCMPersistentTrackID_Invalid];
	AVMutableCompositionTrack *ma = [mix addMutableTrackWithMediaType:AVMediaTypeAudio preferredTrackID:kCMPersistentTrackID_Invalid];
	[mv insertTimeRange:CMTimeRangeMake(kCMTimeZero, v.duration) ofTrack:vt atTime:kCMTimeZero error:nil];
	[ma insertTimeRange:CMTimeRangeMake(kCMTimeZero, CMTimeMinimum(v.duration, s.duration)) ofTrack:st atTime:kCMTimeZero error:nil];
	AVAssetExportSession *e = [[AVAssetExportSession alloc] initWithAsset:mix presetName:AVAssetExportPreset1280x720];
	e.outputURL = out; e.outputFileType = AVFileTypeMPEG4; e.shouldOptimizeForNetworkUse = YES;
	[e exportAsynchronouslyWithCompletionHandler:^{ present(e.status == AVAssetExportSessionStatusCompleted ? out : silent); }];
}

static void make(NSDictionary *go) {
	NSURL *dir = folder(); int n = [go[@"frames"] intValue], fps = [go[@"fps"] intValue], w = [go[@"width"] intValue], h = [go[@"height"] intValue];
	NSURL *silent = [dir URLByAppendingPathComponent:@"silent.mp4"], *out = [dir URLByAppendingPathComponent:@"Iguana Run.mp4"], *sound = [dir URLByAppendingPathComponent:@"sound.wav"];
	[NSFileManager.defaultManager removeItemAtURL:silent error:nil]; [NSFileManager.defaultManager removeItemAtURL:out error:nil];
	AVAssetWriter *wr = n > 0 && fps > 0 && w > 0 && h > 0 ? [AVAssetWriter assetWriterWithURL:silent fileType:AVFileTypeMPEG4 error:nil] : nil;
	if (!wr) { finished(); return; }
	AVAssetWriterInput *in = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:@{
		AVVideoCodecKey: AVVideoCodecTypeH264, AVVideoWidthKey: @(w), AVVideoHeightKey: @(h), AVVideoCompressionPropertiesKey: @{AVVideoAverageBitRateKey: @(8000000)}}];
	AVAssetWriterInputPixelBufferAdaptor *ad = [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:in sourcePixelBufferAttributes:@{
		(id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA), (id)kCVPixelBufferWidthKey: @(w), (id)kCVPixelBufferHeightKey: @(h)}];
	[wr addInput:in];
	if (![wr startWriting]) { finished(); return; }
	[wr startSessionAtSourceTime:kCMTimeZero];
	for (int i = 0; i < n; i++) @autoreleasepool {
		UIImage *im = [UIImage imageWithContentsOfFile:[dir URLByAppendingPathComponent:[NSString stringWithFormat:@"%04d.jpg", i]].path];
		if (!im) continue;
		for (int t = 0; !in.readyForMoreMediaData && t < 1000; t++) [NSThread sleepForTimeInterval:.005];
		CVPixelBufferRef b = NULL;
		if (!in.readyForMoreMediaData || CVPixelBufferPoolCreatePixelBuffer(NULL, ad.pixelBufferPool, &b) != kCVReturnSuccess) break;
		CVPixelBufferLockBaseAddress(b, 0);
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
		CGContextRef g = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(b), w, h, 8, CVPixelBufferGetBytesPerRow(b), cs, kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
		if (g) { CGContextDrawImage(g, CGRectMake(0, 0, w, h), im.CGImage); CGContextRelease(g); }
		CGColorSpaceRelease(cs); CVPixelBufferUnlockBaseAddress(b, 0);
		[ad appendPixelBuffer:b withPresentationTime:CMTimeMake(i, fps)]; CVPixelBufferRelease(b);
	}
	[in markAsFinished];
	[wr finishWritingWithCompletionHandler:^{
		if (wr.status != AVAssetWriterStatusCompleted) finished();
		else if ([NSFileManager.defaultManager fileExistsAtPath:sound.path]) addSound(silent, sound, out);
		else present(silent);
	}];
}

void iguana_share_init() {
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0));
	dispatch_source_set_timer(watch, DISPATCH_TIME_NOW, NSEC_PER_SEC / 4, NSEC_PER_SEC / 10);
	dispatch_source_set_event_handler(watch, ^{
		if (working) return;
		NSURL *f = [folder() URLByAppendingPathComponent:@"go.json"]; NSData *d = [NSData dataWithContentsOfURL:f];
		NSDictionary *go = d ? [NSJSONSerialization JSONObjectWithData:d options:0 error:nil] : nil;
		if (![go isKindOfClass:NSDictionary.class]) return;
		working = YES; [NSFileManager.defaultManager removeItemAtURL:f error:nil]; make(go);
	});
	dispatch_resume(watch);
}
void iguana_share_deinit() { if (watch) dispatch_source_cancel(watch); }
