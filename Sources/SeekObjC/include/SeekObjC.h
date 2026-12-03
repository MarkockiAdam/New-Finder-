#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Runs `block` and returns the Objective-C exception it raised, if any.
/// Swift can't catch these, and NSMetadataQuery raises them on bad input.
NSException *_Nullable SeekCatchException(NS_NOESCAPE void (^block)(void));

NS_ASSUME_NONNULL_END
