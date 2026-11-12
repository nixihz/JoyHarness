#import "CJHAudioSafety.h"

static void JHLogAudioException(NSException *exception) {
    NSLog(@"[agent-deck] AVAudio raised %@: %@", exception.name, exception.reason);
}

BOOL JHStartAudioPlayerNode(AVAudioPlayerNode *node) {
    if (node == nil) { return NO; }
    @try {
        [node play];
        return YES;
    } @catch (NSException *exception) {
        JHLogAudioException(exception);
        return NO;
    }
}

BOOL JHScheduleAudioBuffer(AVAudioPlayerNode *node,
                            AVAudioPCMBuffer *buffer,
                            AVAudioPlayerNodeCompletionCallbackType callbackType,
                            void (^completionHandler)(AVAudioPlayerNodeCompletionCallbackType callbackType)) {
    if (node == nil || buffer == nil) { return NO; }
    @try {
        [node scheduleBuffer:buffer completionCallbackType:callbackType completionHandler:completionHandler];
        return YES;
    } @catch (NSException *exception) {
        JHLogAudioException(exception);
        return NO;
    }
}
