# Production Firestore Rules Deployment Diff

**Status:** Deployed and verified in Phase 12; this diff is the pre-deployment audit record.  
**Pre-deployment ruleset:** projects/arttaste-5f8bc/rulesets/7848660c-c949-42f6-a66e-1ecac9eac3f4  
**Active post-deployment ruleset:** projects/arttaste-5f8bc/rulesets/4ab152b7-3667-4356-9ed7-ae154cddc25f  
**Candidate:** repository `firebase/firestore.rules`  
**Direction:** `-` deployed production, `+` candidate repository

```diff
--- deployed-production-firestore.rules
+++ candidate-firestore.rules
@@ -1,4 +1,4 @@
-ï»¿rules_version = '2';
+rules_version = '2';
 
 service cloud.firestore {
   match /databases/{database}/documents {
@@ -13,6 +13,10 @@
 
     function validAction(action) {
       return action in ['like', 'dislike', 'save', 'skip'];
+    }
+
+    function validReaction(reaction) {
+      return reaction == null || reaction in ['like', 'dislike'];
     }
 
     // The values below mirror docs/02-data-model.md. Keep this list and the
@@ -99,6 +103,39 @@
         && preferences.colors.size() == 0
         && preferences.themes.size() == 0
         && preferences.periods.size() == 0;
+    }
+
+    function validFeaturedArtworkIds(ids) {
+      return ids is list
+        && ids.size() <= 6
+        && (ids.size() == 0 || ids[0] is string)
+        && (ids.size() < 2 || ids[1] is string)
+        && (ids.size() < 3 || ids[2] is string)
+        && (ids.size() < 4 || ids[3] is string)
+        && (ids.size() < 5 || ids[4] is string)
+        && (ids.size() < 6 || ids[5] is string);
+    }
+
+    // Optional profile presentation choices. Featured works are explicit and
+    // owner-only; saved artworks are never copied into this field automatically.
+    function validProfileDesign(design) {
+      return design is map
+        && design.keys().hasOnly([
+          'templateId',
+          'accentId',
+          'featuredArtworkIds'
+        ])
+        && design.templateId in [
+          'minimal_gallery',
+          'art_journal',
+          'vintage_museum',
+          'colorful_scrapbook',
+          'modern_curator'
+        ]
+        && design.accentId in ['warm', 'cool', 'pastel', 'dark', 'neutral']
+        && design.featuredArtworkIds is list
+        && design.featuredArtworkIds.size() <= 6
+        && validFeaturedArtworkIds(design.featuredArtworkIds);
     }
 
     // Users may read and update only their own profile, and only the
@@ -134,6 +171,7 @@
             'preferences',
             'excludedTypes',
             'onboardingCompleted',
+            'profileDesign',
             'updatedAt'
           ])
         && request.resource.data.uid == resource.data.uid
@@ -143,6 +181,10 @@
         && validPreferenceShape(request.resource.data.preferences)
         && validArtworkTypeList(request.resource.data.excludedTypes)
         && (
+          !request.resource.data.keys().hasAny(['profileDesign'])
+          || validProfileDesign(request.resource.data.profileDesign)
+        )
+        && (
           !request.resource.data.diff(resource.data).affectedKeys()
             .hasAny(['onboardingCompleted'])
           || (
@@ -153,10 +195,50 @@
         && request.resource.data.updatedAt == request.time;
 
       allow delete: if false;
-    }
-
-    // Catalog data is read-only for clients. Admin SDK and seed scripts
-    // bypass these rules.
+
+      // Stateful interactions are scoped to the owner and keyed by artworkId.
+      // A single reaction field makes like/dislike mutually exclusive; saved
+      // is independent. Unsave is an update, never a delete.
+      match /interactions/{artworkId} {
+        allow read: if isOwner(uid);
+
+        allow create: if isOwner(uid)
+          && request.resource.data.keys().hasOnly([
+            'artworkId',
+            'reaction',
+            'saved',
+            'createdAt',
+            'updatedAt'
+          ])
+          && request.resource.data.artworkId == artworkId
+          && exists(/databases/$(database)/documents/artworks/$(artworkId))
+          && validReaction(request.resource.data.reaction)
+          && request.resource.data.saved is bool
+          && request.resource.data.createdAt == request.time
+          && request.resource.data.updatedAt == request.time;
+
+        allow update: if isOwner(uid)
+          && request.resource.data.keys().hasOnly([
+            'artworkId',
+            'reaction',
+            'saved',
+            'createdAt',
+            'updatedAt'
+          ])
+          && request.resource.data.artworkId == resource.data.artworkId
+          && exists(/databases/$(database)/documents/artworks/$(artworkId))
+          && validReaction(request.resource.data.reaction)
+          && request.resource.data.saved is bool
+          && request.resource.data.createdAt == resource.data.createdAt
+          && request.resource.data.updatedAt == request.time;
+
+        allow delete: if false;
+      }
+    }
+
+    // Catalog data is read-only for clients. This includes delivery
+    // imageUrl and sourceImageUrl provenance; Admin SDK and seed/migration
+    // scripts are the only writers.
     match /artworks/{artworkId} {
       allow read: if signedIn();
       allow write: if false;
@@ -201,4 +283,3 @@
     }
   }
 }
-

```

