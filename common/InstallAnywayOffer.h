// InstallAnywayOffer.h -- whether Finder offers Install Anyway (common/InstallAnyway.h) in this build. One place for all four that ask: Finder's
// question, the root helper, the switch in Settings > Desktop, the Settings search. Without it an app made for a newer iPadOS or another model gets
// the plain reason and OK, the helper refuses a request, and the part for installd stays where the package has it, loaded by nothing.
//
// Debug builds have it. Release builds have it when the line below says 1: 0 in 1.9.4, its part in installd has not been seen on an iPad yet.
#pragma once
#define MSBD_INSTALL_ANYWAY_RELEASE 0

#ifndef MSBD_INSTALL_ANYWAY_SHIPPED   // (the Mac tests set it themselves)
#if DEBUG
#define MSBD_INSTALL_ANYWAY_SHIPPED 1
#else
#define MSBD_INSTALL_ANYWAY_SHIPPED MSBD_INSTALL_ANYWAY_RELEASE
#endif
#endif
