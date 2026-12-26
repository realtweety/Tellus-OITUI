// OITIContentRules.h -- the Island content queue's drop rules (Island content architecture,
// DESIGN-Island-Content.md section 15).
//
// Phase 3: the rule mechanism, with Rule 1 (charging) live behind the islandQueuingEnabled setting and Rule 2
// (AirPods) inert until phase 4 adds the connection prompt its condition needs. The queue never registers,
// restyles or re-parents an Apple element; it only drops a specific Apple element when a rule fires, by
// ending that element's registration (invalidate -- the mechanism round 2 proved returns cleanly).
//
// To invalidate an Apple element we need its assertion (what -[SAUISystemApertureManager registerElement:]
// returns), so OITIContentRulesInstallHooks wraps that method -- only when the setting is on at launch -- and
// records Apple's registrations weakly (an NSMapTable keyed weakly by the assertion, the research pattern).
// When an Insula notification is about to present, OITIContentRulesNoticeAboutToPresent evaluates the rule
// table and drops a matching registration.
//
// Main thread only, like the rest of the Island content path.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Installs the -[SAUISystemApertureManager registerElement:] tracking hook. Call from the %ctor hook block
// ONLY when islandQueuingEnabled is on (and never in safe mode); a default install (setting off) never calls
// this, so no new hook is present. Calls %orig first and never throws, so it cannot break a registration.
void OITIContentRulesInstallHooks(void);

// Called by the content queue when an Insula notification is about to present (OITIContentQueue's
// enqueueNotificationWithInfo:). Evaluates the rule table; with the setting on, Rule 1 drops a registered
// charging element for good. A no-op when the setting is off, in safe mode, or when nothing matches.
void OITIContentRulesNoticeAboutToPresent(void);

// Rule pair 2 (DESIGN-Rule-Pairs.md): YES when the notice's bundle id is on the owner's suppression list --
// the queue checks this BEFORE the rule table, so a suppressed notice never presents and never triggers the
// yields either. Under the queuing master switch; Apple Mode forces the switch off, so the list is inert
// there and preserved for when it returns. Nil-safe (a notice without a bundle id is never suppressed).
BOOL OITIContentRulesSuppressesNotification(NSString * _Nullable bundleID);

// The content gate (rule pair 3, DESIGN-Rule-Pairs.md): YES while Insula's content is gated off -- today,
// while the quiet-hours window is active. ONE shared query for every presentation path (the queue's three
// enqueue methods, the download tracker, the Hello), so a future gate condition (the Focus state, if that
// feature ever resumes) extends this one function instead of every caller. Main thread, like the rest of the
// content policy.
BOOL OITIContentGateIsActive(void);

NS_ASSUME_NONNULL_END
