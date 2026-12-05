const fs = require('node:fs');
const { before, after, beforeEach, describe, it } = require('node:test');
const assert = require('node:assert/strict');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  deleteDoc,
  serverTimestamp,
} = require('firebase/firestore');

const PROJECT_ID = 'demo-arttaste';

function profile(uid, email) {
  return {
    uid,
    email,
    preferences: emptyPreferences(),
    excludedTypes: [],
    schemaVersion: 1,
    onboardingCompleted: false,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function emptyPreferences() {
  return {
    movements: [],
    artworkTypes: [],
    colors: [],
    themes: [],
    periods: [],
    version: 1,
  };
}

let testEnv;

function dbFor(uid, email) {
  return testEnv
    .authenticatedContext(uid, email ? { email } : undefined)
    .firestore();
}

function anonymousDb() {
  return testEnv.unauthenticatedContext().firestore();
}

async function createAliceProfile() {
  await assertSucceeds(
    setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), profile('alice', 'alice@example.com')),
  );
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync('firebase/firestore.rules', 'utf8'),
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

describe('users/{uid} create', () => {
  it('allows the exact Step 3 profile for the authenticated owner', async () => {
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(
      setDoc(doc(db, 'users/alice'), profile('alice', 'alice@example.com')),
    );

    const snap = await assertSucceeds(getDoc(doc(db, 'users/alice')));
    assert.equal(snap.data().uid, 'alice');
    assert.deepEqual(snap.data().excludedTypes, []);
  });

  it('rejects creating a profile without the incomplete onboarding flag', async () => {
    const data = profile('alice', 'alice@example.com');
    delete data.onboardingCompleted;
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects creating a profile that starts onboarding-complete', async () => {
    const data = profile('alice', 'alice@example.com');
    data.onboardingCompleted = true;
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects anonymous creation', async () => {
    await assertFails(
      setDoc(
        doc(anonymousDb(), 'users/anonymous'),
        profile('anonymous', 'anonymous@example.com'),
      ),
    );
  });

  it('rejects creating another user document', async () => {
    await assertFails(
      setDoc(
        doc(dbFor('bob', 'bob@example.com'), 'users/alice'),
        profile('alice', 'alice@example.com'),
      ),
    );
  });

  it('rejects a mismatched uid field', async () => {
    const data = profile('alice', 'alice@example.com');
    data.uid = 'bob';
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects an email that does not match the auth token', async () => {
    await assertFails(
      setDoc(
        doc(dbFor('alice', 'alice@example.com'), 'users/alice'),
        profile('alice', 'not-alice@example.com'),
      ),
    );
  });

  it('rejects an extra displayName field', async () => {
    const data = profile('alice', 'alice@example.com');
    data.displayName = 'Alice';
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects a missing preference category', async () => {
    const data = profile('alice', 'alice@example.com');
    delete data.preferences.colors;
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects a non-empty default preference array', async () => {
    const data = profile('alice', 'alice@example.com');
    data.preferences.movements = ['impressionism'];
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects non-string preference values on update', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        preferences: {
          ...emptyPreferences(),
          movements: ['impressionism', 42],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects nested objects in preference arrays on update', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        preferences: {
          ...emptyPreferences(),
          colors: [{ tone: 'warm' }],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects unknown string preference values on update', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        preferences: {
          ...emptyPreferences(),
          movements: ['mannerism'],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects an invalid preference version on update', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        preferences: {
          ...emptyPreferences(),
          version: 2,
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects non-string excludedTypes values on update', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        excludedTypes: [42],
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects unknown excludedTypes values on update', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        excludedTypes: ['not_a_type'],
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects non-empty excludedTypes', async () => {
    const data = profile('alice', 'alice@example.com');
    data.excludedTypes = ['painting'];
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects a wrong schemaVersion', async () => {
    const data = profile('alice', 'alice@example.com');
    data.schemaVersion = 2;
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects a client-supplied createdAt', async () => {
    const data = profile('alice', 'alice@example.com');
    data.createdAt = new Date();
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects a missing updatedAt', async () => {
    const data = profile('alice', 'alice@example.com');
    delete data.updatedAt;
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });
});

describe('users/{uid} read and update', () => {
  it('allows the owner to read the profile', async () => {
    await createAliceProfile();
    await assertSucceeds(
      getDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice')),
    );
  });

  it('rejects reading another user profile', async () => {
    await createAliceProfile();
    await assertFails(
      getDoc(doc(dbFor('bob', 'bob@example.com'), 'users/alice')),
    );
  });

  it('allows preferences and excludedTypes updates with a server timestamp', async () => {
    await createAliceProfile();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        preferences: {
          ...emptyPreferences(),
          movements: ['impressionism'],
        },
        excludedTypes: ['sculpture'],
        updatedAt: serverTimestamp(),
      }),
    );

    const snap = await assertSucceeds(getDoc(doc(db, 'users/alice')));
    assert.deepEqual(snap.data().excludedTypes, ['sculpture']);
  });

  it('allows multiple valid string values in each preference list', async () => {
    await createAliceProfile();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        preferences: {
          movements: ['impressionism', 'cubism'],
          artworkTypes: ['painting', 'photography'],
          colors: ['warm', 'cool'],
          themes: ['nature', 'portrait'],
          periods: ['19th_century', 'modern'],
          version: 1,
        },
        excludedTypes: ['sculpture', 'digital_art'],
        updatedAt: serverTimestamp(),
      }),
    );

    const snap = await assertSucceeds(getDoc(doc(db, 'users/alice')));
    assert.deepEqual(snap.data().preferences.movements, ['impressionism', 'cubism']);
    assert.deepEqual(snap.data().excludedTypes, ['sculpture', 'digital_art']);
  });

  it('allows a valid owner profile design update', async () => {
    await createAliceProfile();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        profileDesign: {
          templateId: 'vintage_museum',
          accentId: 'cool',
          featuredArtworkIds: ['met_1', 'met_2'],
        },
        updatedAt: serverTimestamp(),
      }),
    );

    const snap = await assertSucceeds(getDoc(doc(db, 'users/alice')));
    assert.equal(snap.data().profileDesign.templateId, 'vintage_museum');
  });

  it('rejects an unknown profile template', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        profileDesign: {
          templateId: 'freeform_canvas',
          accentId: 'warm',
          featuredArtworkIds: [],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects more than six featured artworks', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        profileDesign: {
          templateId: 'art_journal',
          accentId: 'warm',
          featuredArtworkIds: ['1', '2', '3', '4', '5', '6', '7'],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects non-string featured artwork IDs', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        profileDesign: {
          templateId: 'minimal_gallery',
          accentId: 'warm',
          featuredArtworkIds: [123],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('allows an empty featured artwork list', async () => {
    await createAliceProfile();
    await assertSucceeds(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        profileDesign: {
          templateId: 'minimal_gallery',
          accentId: 'neutral',
          featuredArtworkIds: [],
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('allows onboarding completion with valid preferences', async () => {
    await createAliceProfile();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(
      updateDoc(doc(db, 'users/alice'), {
        preferences: {
          movements: ['impressionism', 'cubism'],
          artworkTypes: ['painting'],
          colors: ['warm'],
          themes: ['nature'],
          periods: ['modern'],
          version: 1,
        },
        excludedTypes: ['sculpture'],
        onboardingCompleted: true,
        updatedAt: serverTimestamp(),
      }),
    );

    const snap = await assertSucceeds(getDoc(doc(db, 'users/alice')));
    assert.equal(snap.data().onboardingCompleted, true);
  });

  it('allows completing onboarding for a legacy profile without the field', async () => {
    const legacyProfile = profile('alice', 'alice@example.com');
    delete legacyProfile.onboardingCompleted;

    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), 'users/alice'),
        legacyProfile,
      );
    });

    await assertSucceeds(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        preferences: {
          movements: ['surrealism'],
          artworkTypes: [],
          colors: [],
          themes: [],
          periods: [],
          version: 1,
        },
        onboardingCompleted: true,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects setting a completed onboarding back to false', async () => {
    await createAliceProfile();
    await assertSucceeds(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        onboardingCompleted: true,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        onboardingCompleted: false,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects email changes', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        email: 'other@example.com',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects adding displayName', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        displayName: 'Alice',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects schemaVersion changes', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        schemaVersion: 2,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects uid changes', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        uid: 'bob',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects preferences.version changes', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        preferences: {
          ...emptyPreferences(),
          version: 2,
        },
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects createdAt changes', async () => {
    await createAliceProfile();
    await assertFails(
      updateDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), {
        createdAt: new Date(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects a full overwrite that changes createdAt', async () => {
    await createAliceProfile();
    const data = profile('alice', 'alice@example.com');
    data.createdAt = new Date();
    await assertFails(
      setDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice'), data),
    );
  });

  it('rejects profile deletion', async () => {
    await createAliceProfile();
    await assertFails(
      deleteDoc(doc(dbFor('alice', 'alice@example.com'), 'users/alice')),
    );
  });
});

describe('users/{uid}/interactions/{artworkId}', () => {
  const path = 'users/alice/interactions/met_1';

  function interaction(artworkId = 'met_1', reaction = 'like', saved = false) {
    return {
      artworkId,
      reaction,
      saved,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    };
  }

  async function seedArtwork(artworkId = 'met_1') {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), `artworks/${artworkId}`), {
        artworkId,
        title: 'Fixture artwork',
        artworkType: 'painting',
      });
    });
  }

  it('allows the owner to create, read, and update state', async () => {
    await seedArtwork();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(setDoc(doc(db, path), interaction()));
    const created = await assertSucceeds(getDoc(doc(db, path)));
    assert.equal(created.data().reaction, 'like');
    assert.equal(created.data().saved, false);

    await assertSucceeds(
      updateDoc(doc(db, path), {
        reaction: 'dislike',
        saved: true,
        updatedAt: serverTimestamp(),
      }),
    );
    const updated = await assertSucceeds(getDoc(doc(db, path)));
    assert.equal(updated.data().reaction, 'dislike');
    assert.equal(updated.data().saved, true);
  });

  it('allows saved to change independently of reaction', async () => {
    await seedArtwork();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(
      setDoc(doc(db, path), interaction('met_1', 'like', false)),
    );
    await assertSucceeds(
      updateDoc(doc(db, path), {
        saved: true,
        updatedAt: serverTimestamp(),
      }),
    );
    const snapshot = await assertSucceeds(getDoc(doc(db, path)));
    assert.equal(snapshot.data().reaction, 'like');
    assert.equal(snapshot.data().saved, true);
  });

  it('does not allow another user to read or write the interaction', async () => {
    await seedArtwork();
    await assertSucceeds(
      setDoc(doc(dbFor('alice', 'alice@example.com'), path), interaction()),
    );

    await assertFails(getDoc(doc(dbFor('bob', 'bob@example.com'), path)));
    await assertFails(
      setDoc(doc(dbFor('bob', 'bob@example.com'), path), interaction()),
    );
    await assertFails(
      updateDoc(doc(dbFor('bob', 'bob@example.com'), path), {
        reaction: 'dislike',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('rejects anonymous interaction writes', async () => {
    await seedArtwork();
    await assertFails(setDoc(doc(anonymousDb(), path), interaction()));
  });

  it('rejects a nonexistent artwork reference and mismatched document ID', async () => {
    await seedArtwork();
    const db = dbFor('alice', 'alice@example.com');
    await assertFails(
      setDoc(
        doc(db, 'users/alice/interactions/met_missing'),
        interaction('met_missing'),
      ),
    );
    await assertFails(setDoc(doc(db, path), interaction('met_other')));
  });

  it('rejects invalid fields and client timestamps', async () => {
    await seedArtwork();
    const db = dbFor('alice', 'alice@example.com');

    const extra = interaction();
    extra.extra = true;
    await assertFails(setDoc(doc(db, path), extra));

    await assertFails(setDoc(doc(db, path), interaction('met_1', 'love')));
    await assertFails(
      setDoc(doc(db, path), { ...interaction(), saved: 'yes' }),
    );
    await assertFails(
      setDoc(doc(db, path), {
        ...interaction(),
        createdAt: new Date(),
      }),
    );
    const missingTime = interaction();
    delete missingTime.updatedAt;
    await assertFails(setDoc(doc(db, path), missingTime));
  });

  it('rejects changing immutable interaction fields and deletion', async () => {
    await seedArtwork();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(setDoc(doc(db, path), interaction()));

    await assertFails(
      updateDoc(doc(db, path), {
        artworkId: 'met_other',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(db, path), {
        createdAt: new Date(),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(deleteDoc(doc(db, path)));
  });

  it('does not allow interaction paths to modify protected collections', async () => {
    await seedArtwork();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(setDoc(doc(db, path), interaction()));

    await assertFails(
      updateDoc(doc(db, 'artworks/met_1'), { title: 'Changed' }),
    );
    await assertFails(
      setDoc(doc(db, 'artists/artist_1'), { name: 'Changed' }),
    );
  });
});

describe('catalog and sponsored-content access', () => {
  async function seedCatalogAndCampaigns() {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const adminDb = context.firestore();
      await setDoc(doc(adminDb, 'artworks/met_catalog'), {
        artworkId: 'met_catalog',
        title: 'Fixture artwork',
        artworkType: 'painting',
      });
      await setDoc(doc(adminDb, 'artists/artist_catalog'), {
        artistId: 'artist_catalog',
        name: 'Fixture artist',
        artistType: 'individual',
      });
      await setDoc(doc(adminDb, 'sponsored_content/active_campaign'), {
        status: 'active',
        title: 'Active campaign',
      });
      await setDoc(doc(adminDb, 'sponsored_content/inactive_campaign'), {
        status: 'inactive',
        title: 'Inactive campaign',
      });
    });
  }

  it('allows signed-in catalog reads and rejects anonymous catalog reads', async () => {
    await seedCatalogAndCampaigns();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(getDoc(doc(db, 'artworks/met_catalog')));
    await assertSucceeds(getDoc(doc(db, 'artists/artist_catalog')));
    await assertFails(getDoc(doc(anonymousDb(), 'artworks/met_catalog')));
    await assertFails(getDoc(doc(anonymousDb(), 'artists/artist_catalog')));
  });

  it('keeps catalog writes prohibited for clients', async () => {
    await seedCatalogAndCampaigns();
    const db = dbFor('alice', 'alice@example.com');
    await assertFails(updateDoc(doc(db, 'artworks/met_catalog'), { title: 'Changed' }));
    await assertFails(
      updateDoc(doc(db, 'artists/artist_catalog'), { name: 'Changed' }),
    );
  });

  it('allows only active sponsored-content reads to signed-in users', async () => {
    await seedCatalogAndCampaigns();
    const db = dbFor('alice', 'alice@example.com');
    await assertSucceeds(getDoc(doc(db, 'sponsored_content/active_campaign')));
    await assertFails(getDoc(doc(db, 'sponsored_content/inactive_campaign')));
    await assertFails(getDoc(doc(anonymousDb(), 'sponsored_content/active_campaign')));
    await assertFails(
      updateDoc(doc(db, 'sponsored_content/active_campaign'), { title: 'Changed' }),
    );
  });
});
