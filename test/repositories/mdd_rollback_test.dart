import "package:ciyue/database/app/app.dart";
import "package:ciyue/repositories/dictionary.dart";
import "package:drift/drift.dart" show Value;
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("failed MDD indexing rolls back batches and permits retry", () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final packs = db.mddAudioListDao;
    final resources = db.mddAudioResourceDao;

    Future<int> writeBatch(int id) async {
      await resources.add([
        MddAudioResourceCompanion(
          key: const Value("sound.wav"),
          blockOffset: const Value(0),
          compressedSize: const Value(10),
          startOffset: const Value(0),
          endOffset: const Value(10),
          mddAudioListId: Value(id),
        ),
      ]);
      return 1;
    }

    await indexMddPack(db, "existing.mdd", "Existing", writeBatch);
    final before = await packs.allOrdered();
    final original = await db.select(db.mddAudioResource).get();
    expect(original, hasLength(1));

    await expectLater(
      indexMddPack(db, "retry.mdd", "Retry", (id) async {
        await writeBatch(id);
        throw StateError("Index stream failed after the first batch");
      }),
      throwsStateError,
    );
    expect(await packs.existMddAudio("retry.mdd"), isFalse);
    expect(await packs.allOrdered(), before);
    expect(await db.select(db.mddAudioResource).get(), original);

    await indexMddPack(db, "retry.mdd", "Retry", writeBatch);
    final rows = await packs.allOrdered();
    expect(rows, hasLength(2));
    final retry = rows.singleWhere((row) => row.path == "retry.mdd");
    expect(await resources.countByMddAudioID(retry.id), 1);
    expect(await resources.countByMddAudioID(before.single.id), 1);
  });
}
