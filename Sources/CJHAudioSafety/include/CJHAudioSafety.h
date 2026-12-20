#ifndef CJH_AUDIO_SAFETY_H
#define CJH_AUDIO_SAFETY_H

#import <AVFoundation/AVFoundation.h>

/// A device change between reading the hardware format and installing the tap
/// can cause AVFAudio to raise an Objective-C exception.
BOOL JHInstallAudioInputTap(AVAudioInputNode *_Nonnull input,
                            AVAudioFrameCount bufferSize,
                            AVAudioFormat *_Nonnull format,
                            AVAudioNodeTapBlock _Nonnull block);

/// Starts an AVAudioPlayerNode and reports AVFAudio's Objective-C exception
/// as a plain failure instead of an abort. Swift cannot catch an NSException,
/// so an unguarded `play()` terminates the whole app when the engine rebuilt
/// its graph after an audio device reconfiguration.
BOOL JHStartAudioPlayerNode(AVAudioPlayerNode *_Nullable node);

/// Schedules a buffer on the player node with the same exception guard.
BOOL JHScheduleAudioBuffer(AVAudioPlayerNode *_Nullable node,
                            AVAudioPCMBuffer *_Nullable buffer,
                            AVAudioPlayerNodeCompletionCallbackType callbackType,
                            void (^_Nullable completionHandler)(AVAudioPlayerNodeCompletionCallbackType callbackType));

#endif
