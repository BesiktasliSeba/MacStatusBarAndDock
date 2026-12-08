// AudioTitle.h -- when the menu bar shows its Audio title (1.7.8): the system's audio controller's answer, one rule (StatusBar.x
// DMAudioPlayingAnswer). Plain C, so the Mac test (tools/test-audiotitle.c) runs this very code.
//  - playingSomewhere: AVSystemController_AudioIsPlayingSomewhereAttribute -- 1 / 0, or -1 when the controller gave no boolean;
//  - sessions: how many playing sessions it listed (PlayingSessionsDescriptionAttribute), -1 when it gave no list.
// Sound decides: the flag is the system's own "audio is playing somewhere" (YES while Spotify, YouTube, Safari or Twitter play, two at once too:
// M1 15.6.1, KT-tested 23 Sep). A session listed as playing is no proof of sound: Spotify's home feed played a muted preview after Stage Manager
// relaunched it (A12Z 18.5, 1 Nov) -- listed, MediaRemote "playing 1", the flag 0, nothing audible -- and the title showed, because until 1.7.8
// any listed session counted. The list still names the apps in the menu; it decides the title only when the flag is not there.
#pragma once

static inline int MSBDAudioTitlePlaying(int playingSomewhere, long sessions) {
    if (playingSomewhere == 0 || playingSomewhere == 1) return playingSomewhere;
    return sessions > 0;
}

// 1.8.9.7: when the next question to the media server is due, in seconds after the last one (StatusBar.x DMWatchAudioPlaying). Each
// question is two synchronous reads of the system's audio controller; once a second that was about 7,200 media-server round trips an hour with
// nothing playing at all.
//  events: the system's play-state notification (AVSystemController's "some session is playing" changed -- SpringBoard itself takes it on 15.6.1
//          and 16.7.7) was found on this iPadOS and no start has been missed since the respring (MSBDAudioStartMissed);
//  flag / sessions: the last answer, as MSBDAudioTitlePlaying takes them (-1: none); shown: the Audio title is up (its 3 s grace needs the reads);
//  menuOpen: a menu is open (the Audio menu's rows follow the list).
// Without the notification, or with anything playing, listed (a muted session too), unknown, shown or open: once a second, as before. Only when
// all is quiet does the notification ask at once when a session starts, with a safety read every kMSBDAudioSafetyRead seconds.
#define kMSBDAudioSafetyRead 15.0
static inline double MSBDAudioNextRead(int events, int flag, long sessions, int shown, int menuOpen) {
    if (!events || flag != 0 || sessions != 0 || shown || menuOpen) return 1.0;
    return kMSBDAudioSafetyRead;
}
// A start the notification missed: a read made at the quiet pace found something playing or listed, and no notification came since the read
// before it (nor while it was asked). Then the notification is not trusted again until the next respring: once a second, as before.
static inline int MSBDAudioStartMissed(int quietPace, int flag, long sessions, int eventSince) {
    return quietPace && !eventSince && (flag == 1 || sessions > 0);
}
