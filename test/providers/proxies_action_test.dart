import 'dart:async';

import 'package:drift/native.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/database/database.dart' as db;
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:riverpod/riverpod.dart';

import '../helpers/test_profiles.dart';

class MockCoreHandlerInterface extends Mock implements CoreHandlerInterface {}

class _AppliedSetupAction extends SetupAction {
  static var applied = true;
  static var pushCount = 0;

  @override
  Future<bool> inputsApplied() async => applied;

  @override
  int get pushes => pushCount;
}

const _testUrl = 'http://delay.test';

Group _group(String name, List<Proxy> all) =>
    Group(type: GroupType.Selector, name: name, all: all);

const _proxy = Proxy(name: 'HK-01', type: 'ss');

Profile _selectedProfile(String proxyName) => Profile(
  id: 1,
  autoUpdateDuration: Duration.zero,
  selectedMap: {'Proxy': proxyName},
);

final _delayKey = delayTestKey(_testUrl, 'HK-01');

ProviderContainer _delayContainer(ProviderContainer Function() build) {
  final container = build();
  container.read(appSettingProvider.notifier).value = const AppSettingProps(
    testUrl: _testUrl,
  );
  return container;
}

ProxiesData _fallbackData({required String fixed}) => ProxiesData(
  all: const ['Auto', 'Proxy'],
  proxies: Map<String, dynamic>.from({
    'Auto': Map<String, dynamic>.from({
      'name': 'Auto',
      'type': 'Fallback',
      'now': 'HK-01',
      'fixed': fixed,
      'all': ['HK-01', 'HK-02'],
    }),
    'Proxy': Map<String, dynamic>.from({
      'name': 'Proxy',
      'type': 'Selector',
      'now': 'HK-01',
      'all': ['HK-01', 'HK-02'],
    }),
    'HK-01': Map<String, dynamic>.from({'name': 'HK-01', 'type': 'ss'}),
    'HK-02': Map<String, dynamic>.from({'name': 'HK-02', 'type': 'ss'}),
  }),
);

const _pinnedProfile = Profile(
  id: 1,
  autoUpdateDuration: Duration.zero,
  selectedMap: {'Auto': 'HK-02', 'Proxy': 'HK-02'},
);

ExternalProvider _provider(String name, {int count = 1}) => ExternalProvider(
  name: name,
  type: 'Proxy',
  count: count,
  vehicleType: 'HTTP',
  updateAt: DateTime.utc(2026),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockCoreHandlerInterface core;

  setUpAll(() async {
    registerFallbackValue(
      const ChangeProxyParams(groupName: 'G', proxyName: 'P'),
    );
    registerFallbackValue(Duration.zero);
    core = MockCoreHandlerInterface();
    await AppLocalizations.load(const Locale('en'));
  });

  setUp(() {
    reset(core);
    _AppliedSetupAction.applied = true;
    _AppliedSetupAction.pushCount = 0;
  });

  ProviderContainer buildContainer({
    Profile? profile,
    List<Profile> others = const [],
  }) {
    final container = ProviderContainer(
      overrides: [
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
        profilesProvider.overrideWith(
          () => TestProfiles([?profile, ...others]),
        ),
        currentProfileIdProvider.overrideWithBuild((_, _) => profile?.id),
        setupActionProvider.overrideWith(_AppliedSetupAction.new),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  ProxiesAction actionOf(ProviderContainer container) =>
      container.read(proxiesActionProvider.notifier);

  ProviderContainer runningContainer() {
    final container = buildContainer();
    container.read(initProvider.notifier).value = true;
    container.read(runTimeProvider.notifier).value = 1;
    return container;
  }

  group('the first group of a profile just added', () {
    final profile = Profile.normal(label: 'P');

    void answerTwoGroups() {
      when(core.getProxies).thenAnswer(
        (_) async => ProxiesData(
          all: const ['Proxy', 'Auto'],
          proxies: Map<String, dynamic>.from({
            for (final name in ['Proxy', 'Auto'])
              name: Map<String, dynamic>.from({
                'name': name,
                'type': 'Selector',
                'hidden': false,
                'now': 'HK-01',
                'all': ['HK-01'],
              }),
            'HK-01': Map<String, dynamic>.from({'name': 'HK-01', 'type': 'ss'}),
          }),
        ),
      );
    }

    test(
      'opens once its groups arrive, then stays as the user leaves it',
      () async {
        answerTwoGroups();
        final container = buildContainer(profile: profile);
        final action = actionOf(container);
        action.unfoldFirstGroupOnce(profile.id);

        await action.updateGroups();
        expect(container.read(unfoldSetProvider), {'Proxy'});

        action.updateCurrentUnfoldSet({});
        await action.updateGroups();
        expect(container.read(unfoldSetProvider), isEmpty);
      },
    );

    test('a profile that was not just added keeps its groups folded', () async {
      answerTwoGroups();
      final container = buildContainer(profile: profile);

      await actionOf(container).updateGroups();

      expect(container.read(unfoldSetProvider), isEmpty);
    });

    test('only a new profile is marked, not an edit of one', () async {
      answerTwoGroups();
      final container = buildContainer(profile: profile);
      container.listen(currentProfileIdProvider, (_, _) {});
      final profiles = container.read(profilesActionProvider.notifier);

      profiles.putProfile(profile.copyWith(label: 'Renamed'));
      await actionOf(container).updateGroups();
      expect(container.read(unfoldSetProvider), isEmpty);

      final added = Profile.normal(label: 'Added');
      profiles.putProfile(added);
      container.read(currentProfileIdProvider.notifier).value = added.id;
      await actionOf(container).updateGroups();
      expect(container.read(unfoldSetProvider), {'Proxy'});
    });
  });

  group('updateGroups', () {
    test('a refresh that a later one overtook leaves its groups', () async {
      ProxiesData oneGroup(String name) => ProxiesData(
        all: [name],
        proxies: Map<String, dynamic>.from({
          name: Map<String, dynamic>.from({
            'name': name,
            'type': 'Selector',
            'now': 'HK-01',
            'all': ['HK-01'],
          }),
          'HK-01': Map<String, dynamic>.from({'name': 'HK-01', 'type': 'ss'}),
        }),
      );
      final stale = Completer<ProxiesData>();
      final answers = [stale.future, Future.value(oneGroup('Current'))];
      when(core.getProxies).thenAnswer((_) => answers.removeAt(0));
      final container = buildContainer();
      final action = actionOf(container);

      final first = action.updateGroups();
      await action.updateGroups();
      stale.complete(oneGroup('Stale'));
      await first;

      expect(container.read(groupsProvider).map((group) => group.name), [
        'Current',
      ]);
    });

    test('publishes the groups derived from core proxy data', () async {
      when(core.getProxies).thenAnswer(
        (_) async => ProxiesData(
          all: const ['Proxy', 'Direct'],
          proxies: Map<String, dynamic>.from({
            'Proxy': Map<String, dynamic>.from({
              'name': 'Proxy',
              'type': 'Selector',
              'now': 'HK-01',
              'all': ['HK-01'],
            }),
            'Direct': Map<String, dynamic>.from({
              'name': 'Direct',
              'type': 'Direct',
            }),
            'HK-01': Map<String, dynamic>.from({'name': 'HK-01', 'type': 'ss'}),
          }),
        ),
      );
      final container = buildContainer();

      await actionOf(container).updateGroups();

      final groups = container.read(groupsProvider);
      expect(groups.map((group) => group.name), ['Proxy']);
      expect(groups.single.all.map((proxy) => proxy.name), ['HK-01']);
    });

    test(
      'publishes the groups once a retry succeeds after core throws',
      () async {
        var attempt = 0;
        when(core.getProxies).thenAnswer((_) async {
          attempt++;
          if (attempt == 1) {
            throw StateError('core down');
          }
          return ProxiesData(
            all: const ['Proxy', 'Direct'],
            proxies: Map<String, dynamic>.from({
              'Proxy': Map<String, dynamic>.from({
                'name': 'Proxy',
                'type': 'Selector',
                'now': 'HK-01',
                'all': ['HK-01'],
              }),
              'Direct': Map<String, dynamic>.from({
                'name': 'Direct',
                'type': 'Direct',
              }),
              'HK-01': Map<String, dynamic>.from({
                'name': 'HK-01',
                'type': 'ss',
              }),
            }),
          );
        });
        final container = buildContainer();

        await actionOf(container).updateGroups();

        final groups = container.read(groupsProvider);
        expect(groups.map((group) => group.name), ['Proxy']);
        verify(core.getProxies).called(2);
      },
    );

    test(
      'clears the groups once retry is exhausted after core throws',
      () async {
        when(core.getProxies).thenThrow(StateError('core down'));
        final container = buildContainer();
        container.read(groupsProvider.notifier).value = [
          _group('Stale', const []),
        ];

        await actionOf(container).updateGroups();

        expect(container.read(groupsProvider), isEmpty);
        verify(core.getProxies).called(3);
      },
    );

    test('drops a pin the Core no longer holds', () async {
      when(core.getProxies).thenAnswer((_) async => _fallbackData(fixed: ''));
      final container = buildContainer(profile: _pinnedProfile);

      await actionOf(container).updateGroups();

      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Auto': '',
        'Proxy': 'HK-02',
      });
    });

    test('keeps a pin the Core still holds', () async {
      when(
        core.getProxies,
      ).thenAnswer((_) async => _fallbackData(fixed: 'HK-02'));
      final container = buildContainer(profile: _pinnedProfile);

      await actionOf(container).updateGroups();

      expect(
        container.read(currentProfileProvider)?.selectedMap,
        _pinnedProfile.selectedMap,
      );
    });

    test('never takes a pin back from the Core', () async {
      when(
        core.getProxies,
      ).thenAnswer((_) async => _fallbackData(fixed: 'HK-02'));
      final container = buildContainer(
        profile: _pinnedProfile.copyWith(selectedMap: const {'Auto': ''}),
      );

      await actionOf(container).updateGroups();

      expect(container.read(currentProfileProvider)?.selectedMap, {'Auto': ''});
    });

    test('a read that overlapped a config push changes no pins', () async {
      final data = Completer<ProxiesData>();
      when(core.getProxies).thenAnswer((_) => data.future);
      final container = buildContainer(profile: _pinnedProfile);

      final reading = actionOf(container).updateGroups();
      _AppliedSetupAction.pushCount++;
      data.complete(_fallbackData(fixed: ''));
      await reading;

      expect(
        container.read(currentProfileProvider)?.selectedMap,
        _pinnedProfile.selectedMap,
      );
    });

    test('leaves the pins alone until the Core runs this profile', () async {
      _AppliedSetupAction.applied = false;
      when(core.getProxies).thenAnswer((_) async => _fallbackData(fixed: ''));
      final container = buildContainer(profile: _pinnedProfile);

      await actionOf(container).updateGroups();

      expect(
        container.read(currentProfileProvider)?.selectedMap,
        _pinnedProfile.selectedMap,
      );
    });

    test('a read that outlives a profile switch changes no pins', () async {
      final data = Completer<ProxiesData>();
      when(core.getProxies).thenAnswer((_) => data.future);
      final other = _pinnedProfile.copyWith(id: 2);
      final container = buildContainer(
        profile: _pinnedProfile,
        others: [other],
      );

      container.listen(currentProfileIdProvider, (_, _) {});
      final reading = actionOf(container).updateGroups();
      container.read(currentProfileIdProvider.notifier).value = 2;
      data.complete(_fallbackData(fixed: ''));
      await reading;

      expect(
        container.read(currentProfileProvider)?.selectedMap,
        other.selectedMap,
      );
    });

    test(
      'a change still out keeps its pin when an earlier one settles',
      () async {
        final answers = [
          Completer<ChangeProxyResult>(),
          Completer<ChangeProxyResult>(),
        ];
        var call = 0;
        when(
          () => core.changeProxy(any()),
        ).thenAnswer((_) => answers[call++].future);
        when(core.getProxies).thenAnswer((_) async => _fallbackData(fixed: ''));
        final container = buildContainer(
          profile: _pinnedProfile.copyWith(selectedMap: const {}),
        );
        final action = actionOf(container);

        final first = action.changeProxy(groupName: 'Auto', proxyName: 'HK-01');
        final second = action.changeProxy(
          groupName: 'Auto',
          proxyName: 'HK-02',
        );
        answers[0].complete(const ChangeProxyResult());
        await first;
        await action.updateGroups();
        answers[1].complete(const ChangeProxyResult());
        await second;

        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Auto': 'HK-02',
        });
      },
    );

    test('keeps a pin the Core has not taken yet', () async {
      final answer = Completer<ChangeProxyResult>();
      when(() => core.changeProxy(any())).thenAnswer((_) => answer.future);
      when(core.getProxies).thenAnswer((_) async => _fallbackData(fixed: ''));
      final container = buildContainer(
        profile: _pinnedProfile.copyWith(selectedMap: const {}),
      );
      final action = actionOf(container);

      final switching = action.changeProxy(
        groupName: 'Auto',
        proxyName: 'HK-02',
      );
      final reading = action.updateGroups();
      answer.complete(const ChangeProxyResult());
      await (switching, reading).wait;

      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Auto': 'HK-02',
      });
    });

    test('a core status change alone does not clear the groups', () {
      final container = buildContainer();
      actionOf(container);
      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
      container.read(groupsProvider.notifier).value = [
        _group('Stale', const []),
      ];

      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;

      expect(container.read(groupsProvider).map((group) => group.name), [
        'Stale',
      ]);
    });
  });

  group('changeProxy', () {
    setUp(() {
      when(
        () => core.changeProxy(any()),
      ).thenAnswer((_) async => const ChangeProxyResult(changed: true));
      when(core.closeConnections).thenAnswer((_) async => true);
      when(core.resetConnections).thenAnswer((_) async => true);
    });

    test('closes connections when enabled', () async {
      final container = runningContainer();
      container.read(appSettingProvider.notifier).value = const AppSettingProps(
        closeConnections: true,
      );

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      verify(
        () => core.changeProxy(
          const ChangeProxyParams(groupName: 'Proxy', proxyName: 'HK-01'),
        ),
      ).called(1);
      verify(core.closeConnections).called(1);
      verifyNever(core.resetConnections);
    });

    test('resets connections instead when the setting is off', () async {
      final container = buildContainer();
      container.read(appSettingProvider.notifier).value = const AppSettingProps(
        closeConnections: false,
      );

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      verify(core.resetConnections).called(1);
      verifyNever(core.closeConnections);
    });

    test('a failing connection reset does not fail the switch', () async {
      when(core.closeConnections).thenThrow(
        const CoreMethodException(
          code: 'transport_disconnected',
          message: 'Core RPC client is closed',
        ),
      );
      final container = buildContainer(profile: _selectedProfile('HK-00'));
      container.read(appSettingProvider.notifier).value = const AppSettingProps(
        closeConnections: true,
      );

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      verify(core.closeConnections).called(1);
      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-01',
      });
    });

    test('skips the connection reset when the switch itself fails', () async {
      when(() => core.changeProxy(any())).thenThrow(StateError('core down'));
      final container = runningContainer();

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      verifyNever(core.closeConnections);
      verifyNever(core.resetConnections);
    });

    test(
      'skips the connection reset when the Core reports no change',
      () async {
        when(
          () => core.changeProxy(any()),
        ).thenAnswer((_) async => const ChangeProxyResult(changed: false));
        final container = runningContainer();

        await actionOf(
          container,
        ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

        verifyNever(core.closeConnections);
        verifyNever(core.resetConnections);
      },
    );

    test('rolls the selection back when the Core answers a message', () async {
      when(() => core.changeProxy(any())).thenAnswer(
        (_) async => const ChangeProxyResult(message: 'proxy not exist'),
      );
      final container = buildContainer(profile: _selectedProfile('HK-00'));

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      verifyNever(core.closeConnections);
      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-00',
      });
    });

    test('commits the selection the Core accepted', () async {
      final container = buildContainer(profile: _selectedProfile('HK-00'));

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-01',
      });
    });

    test('rolls the selection back when the switch fails', () async {
      when(() => core.changeProxy(any())).thenThrow(StateError('core down'));
      final container = buildContainer(profile: _selectedProfile('HK-00'));

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-00',
      });
    });

    test(
      'rolls back to the last selection the Core applied, not the last tap',
      () async {
        when(() => core.changeProxy(any())).thenThrow(StateError('core down'));
        final container = buildContainer(profile: _selectedProfile('HK-00'));
        final action = actionOf(container);

        action.changeProxyDebounce('Proxy', 'HK-01');
        action.changeProxyDebounce('Proxy', 'HK-02');
        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Proxy': 'HK-02',
        });

        await action.changeProxy(groupName: 'Proxy', proxyName: 'HK-02');

        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Proxy': 'HK-00',
        });
        debouncer.cancel((FunctionTag.changeProxy, 1, 'Proxy'));
      },
    );

    test(
      'a pick made before a profile switch stays with its profile',
      () async {
        const other = Profile(
          id: 2,
          autoUpdateDuration: Duration.zero,
          selectedMap: {'Proxy': 'HK-00'},
        );
        final container = buildContainer(
          profile: _selectedProfile('HK-00'),
          others: [other],
        );

        container.listen(currentProfileIdProvider, (_, _) {});
        actionOf(container).changeProxyDebounce('Proxy', 'HK-01');
        container.read(currentProfileIdProvider.notifier).value = other.id;
        await Future<void>.delayed(const Duration(milliseconds: 700));

        verifyNever(() => core.changeProxy(any()));
        final profiles = container.read(profilesProvider);
        expect(profiles.getProfile(1)?.selectedMap, {'Proxy': 'HK-01'});
        expect(profiles.getProfile(2)?.selectedMap, {'Proxy': 'HK-00'});
      },
    );

    test('a switch failing after a later one leaves the later pick', () async {
      final firstAnswer = Completer<ChangeProxyResult>();
      when(
        () => core.changeProxy(
          const ChangeProxyParams(groupName: 'Proxy', proxyName: 'HK-01'),
        ),
      ).thenAnswer((_) => firstAnswer.future);
      final container = buildContainer(profile: _selectedProfile('HK-00'));
      final action = actionOf(container);

      final first = action.changeProxy(groupName: 'Proxy', proxyName: 'HK-01');
      await action.changeProxy(groupName: 'Proxy', proxyName: 'HK-02');
      firstAnswer.completeError(StateError('timed out'));
      await first;

      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-02',
      });
    });

    group('two picks still waiting on the Core', () {
      late Map<String, Completer<ChangeProxyResult>> answers;
      late ProviderContainer container;

      setUp(() {
        answers = {
          for (final name in ['HK-01', 'HK-02'])
            name: Completer<ChangeProxyResult>(),
        };
        when(() => core.changeProxy(any())).thenAnswer(
          (invocation) =>
              answers[(invocation.positionalArguments.single
                          as ChangeProxyParams)
                      .proxyName]!
                  .future,
        );
        container = buildContainer(profile: _selectedProfile('HK-00'));
      });

      Future<Map<String, String>?> settle(List<(String, bool)> outcomes) async {
        final action = actionOf(container);
        final first = action.changeProxy(
          groupName: 'Proxy',
          proxyName: 'HK-01',
        );
        final second = action.changeProxy(
          groupName: 'Proxy',
          proxyName: 'HK-02',
        );
        for (final (name, accepted) in outcomes) {
          if (accepted) {
            answers[name]!.complete(const ChangeProxyResult());
          } else {
            answers[name]!.completeError(StateError('timed out'));
          }
          await pumpEventQueue();
        }
        await Future.wait([first, second]);
        return container.read(currentProfileProvider)?.selectedMap;
      }

      test(
        'both failing, the later first, leave the pick the Core runs',
        () async {
          expect(await settle([('HK-02', false), ('HK-01', false)]), {
            'Proxy': 'HK-00',
          });
        },
      );

      test(
        'both failing, the earlier first, leave the pick the Core runs',
        () async {
          expect(await settle([('HK-01', false), ('HK-02', false)]), {
            'Proxy': 'HK-00',
          });
        },
      );

      test('an earlier pick accepted after the later failed is kept', () async {
        expect(await settle([('HK-02', false), ('HK-01', true)]), {
          'Proxy': 'HK-01',
        });
      });

      test('a later pick accepted after the earlier failed is kept', () async {
        expect(await settle([('HK-01', false), ('HK-02', true)]), {
          'Proxy': 'HK-02',
        });
      });
    });

    test('a debounced pick failing after the one before it failed leaves the '
        'pick the Core runs', () async {
      final first = Completer<ChangeProxyResult>();
      when(() => core.changeProxy(any())).thenAnswer((invocation) {
        final params =
            invocation.positionalArguments.single as ChangeProxyParams;
        return params.proxyName == 'HK-01'
            ? first.future
            : Future.error(StateError('timed out'));
      });
      final container = buildContainer(profile: _selectedProfile('HK-00'));
      final action = actionOf(container);

      final sent = action.changeProxy(groupName: 'Proxy', proxyName: 'HK-01');
      action.changeProxyDebounce('Proxy', 'HK-02');
      first.completeError(StateError('timed out'));
      await sent;
      await Future<void>.delayed(const Duration(milliseconds: 700));

      verify(
        () => core.changeProxy(
          const ChangeProxyParams(groupName: 'Proxy', proxyName: 'HK-02'),
        ),
      ).called(1);
      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-00',
      });
    });

    test('a debounced pick failing after the one before it went through rolls '
        'back to that one', () async {
      final first = Completer<ChangeProxyResult>();
      when(() => core.changeProxy(any())).thenAnswer((invocation) {
        final params =
            invocation.positionalArguments.single as ChangeProxyParams;
        return params.proxyName == 'HK-01'
            ? first.future
            : Future.error(StateError('timed out'));
      });
      final container = buildContainer(profile: _selectedProfile('HK-00'));
      final action = actionOf(container);

      final sent = action.changeProxy(groupName: 'Proxy', proxyName: 'HK-01');
      action.changeProxyDebounce('Proxy', 'HK-02');
      first.complete(const ChangeProxyResult());
      await sent;
      await Future<void>.delayed(const Duration(milliseconds: 700));

      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-01',
      });
    });

    group('a switch whose answer was lost', () {
      const lost = CoreMethodException(code: 'no_response', message: 'lost');

      ProxiesData running(String now) => ProxiesData(
        all: const ['Proxy'],
        proxies: Map<String, dynamic>.from({
          'Proxy': Map<String, dynamic>.from({
            'name': 'Proxy',
            'type': 'Selector',
            'now': now,
            'all': ['HK-00', 'HK-01'],
          }),
        }),
      );

      test('stands when the Core runs it', () async {
        when(() => core.changeProxy(any())).thenThrow(lost);
        when(core.getProxies).thenAnswer((_) async => running('HK-01'));
        when(core.resetConnections).thenAnswer((_) async => true);
        when(core.closeConnections).thenAnswer((_) async => true);
        final container = buildContainer(profile: _selectedProfile('HK-00'));

        await actionOf(
          container,
        ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Proxy': 'HK-01',
        });
      });

      test('rolls back when the Core does not', () async {
        when(() => core.changeProxy(any())).thenThrow(lost);
        when(core.getProxies).thenAnswer((_) async => running('HK-00'));
        final container = buildContainer(profile: _selectedProfile('HK-00'));

        await actionOf(
          container,
        ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Proxy': 'HK-00',
        });
      });

      ProxiesData testing({required String now, required String fixed}) =>
          ProxiesData(
            all: const ['Proxy'],
            proxies: Map<String, dynamic>.from({
              'Proxy': Map<String, dynamic>.from({
                'name': 'Proxy',
                'type': 'URLTest',
                'now': now,
                'fixed': fixed,
                'all': ['HK-00', 'HK-01'],
              }),
            }),
          );

      test('a cleared pin stands once the Core holds none', () async {
        when(() => core.changeProxy(any())).thenThrow(lost);
        when(
          core.getProxies,
        ).thenAnswer((_) async => testing(now: 'HK-00', fixed: ''));
        when(core.resetConnections).thenAnswer((_) async => true);
        when(core.closeConnections).thenAnswer((_) async => true);
        final container = buildContainer(profile: _selectedProfile('HK-00'));

        await actionOf(
          container,
        ).changeProxy(groupName: 'Proxy', proxyName: '');

        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Proxy': '',
        });
      });

      test('a pin is not taken for one when the group only tested its way '
          'to that node', () async {
        when(() => core.changeProxy(any())).thenThrow(lost);
        when(
          core.getProxies,
        ).thenAnswer((_) async => testing(now: 'HK-01', fixed: ''));
        final container = buildContainer(profile: _selectedProfile('HK-00'));

        await actionOf(
          container,
        ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

        expect(container.read(currentProfileProvider)?.selectedMap, {
          'Proxy': 'HK-00',
        });
      });
    });

    test('a switch made directly, from the tray say, drops an older pick '
        'still in its debounce', () async {
      when(
        () => core.changeProxy(any()),
      ).thenAnswer((_) async => const ChangeProxyResult());
      final container = buildContainer(profile: _selectedProfile('HK-00'));
      final action = actionOf(container);

      action.changeProxyDebounce('Proxy', 'HK-01');
      await action.changeProxy(groupName: 'Proxy', proxyName: 'HK-02');
      await Future<void>.delayed(const Duration(milliseconds: 700));

      verifyNever(
        () => core.changeProxy(
          const ChangeProxyParams(groupName: 'Proxy', proxyName: 'HK-01'),
        ),
      );
      expect(container.read(currentProfileProvider)?.selectedMap, {
        'Proxy': 'HK-02',
      });
    });

    test('a failed switch rolls back the profile it was made in', () async {
      const other = Profile(
        id: 2,
        autoUpdateDuration: Duration.zero,
        selectedMap: {'Proxy': 'HK-05'},
      );
      final container = buildContainer(
        profile: _selectedProfile('HK-00'),
        others: [other],
      );
      container.listen(currentProfileIdProvider, (_, _) {});
      when(() => core.changeProxy(any())).thenAnswer((_) async {
        container.read(currentProfileIdProvider.notifier).value = other.id;
        throw StateError('core down');
      });

      await actionOf(
        container,
      ).changeProxy(groupName: 'Proxy', proxyName: 'HK-01');

      final profiles = container.read(profilesProvider);
      expect(profiles.getProfile(1)?.selectedMap, {'Proxy': 'HK-00'});
      expect(profiles.getProfile(2)?.selectedMap, {'Proxy': 'HK-05'});
    });
  });

  group('proxyDelayTest', () {
    test('marks the node pending while it runs, then records it', () async {
      late ProviderContainer container;
      final observed = <bool>[];
      when(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).thenAnswer((
        _,
      ) async {
        observed.add(
          container.read(pendingDelayTestsProvider).containsKey(_delayKey),
        );
        return const Delay(name: 'HK-01', url: _testUrl, value: 128);
      });
      container = _delayContainer(buildContainer);

      await actionOf(container).proxyDelayTest(_proxy);

      expect(observed, [true]);
      expect(container.read(delayDataSourceProvider)[_testUrl]?['HK-01'], 128);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('keeps the last measurement when the Core does not answer', () async {
      when(
        () => core.asyncTestDelay(_testUrl, 'HK-01', any()),
      ).thenAnswer((_) async => null);
      final container = _delayContainer(buildContainer);
      container
          .read(delayDataSourceProvider.notifier)
          .setDelay(const Delay(name: 'HK-01', url: _testUrl, value: 42));

      await actionOf(container).proxyDelayTest(_proxy);

      expect(container.read(delayDataSourceProvider)[_testUrl]?['HK-01'], 42);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('falls back to untested when a throwing call had no value', () async {
      when(
        () => core.asyncTestDelay(_testUrl, 'HK-01', any()),
      ).thenThrow(StateError('channel is gone'));
      final container = _delayContainer(buildContainer);

      await actionOf(container).proxyDelayTest(_proxy);

      expect(container.read(delayDataSourceProvider)[_testUrl]?['HK-01'], null);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('does nothing when the resolved proxy name is empty', () async {
      final container = buildContainer();

      await actionOf(container).proxyDelayTest(const Proxy(name: '', type: ''));

      expect(container.read(delayDataSourceProvider), isEmpty);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
      verifyNever(() => core.asyncTestDelay(any(), any(), any()));
    });
  });

  group('delayTest', () {
    test('measures every proxy and bumps the sort counter', () async {
      when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer(
        (invocation) async => Delay(
          name: invocation.positionalArguments[1] as String,
          url: _testUrl,
          value: 10,
        ),
      );
      final container = _delayContainer(buildContainer);
      final before = container.read(sortNumProvider);

      await actionOf(
        container,
      ).delayTest(const [_proxy, Proxy(name: 'HK-02', type: 'ss')]);

      final delays = container.read(delayDataSourceProvider)[_testUrl];
      expect(delays?['HK-01'], 10);
      expect(delays?['HK-02'], 10);
      expect(container.read(sortNumProvider), before + 1);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('lands a run of quick results in batches, not one per node', () async {
      when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer(
        (invocation) async => Delay(
          name: invocation.positionalArguments[1] as String,
          url: _testUrl,
          value: 10,
        ),
      );
      final container = _delayContainer(buildContainer);
      var delayChanges = 0;
      var pendingChanges = 0;
      container.listen(delayDataSourceProvider, (_, _) => delayChanges++);
      container.listen(pendingDelayTestsProvider, (_, _) => pendingChanges++);
      final proxies = List.generate(
        1000,
        (index) => Proxy(name: 'HK-$index', type: 'ss'),
      );

      await actionOf(container).delayTest(proxies);

      expect(
        container.read(delayDataSourceProvider)[_testUrl],
        hasLength(1000),
      );
      expect(container.read(pendingDelayTestsProvider), isEmpty);
      expect(delayChanges, 1);
      expect(pendingChanges, lessThanOrEqualTo(2));
    });

    test(
      'marks only nodes the pool runs as running, the rest queued',
      () async {
        final answers = <String, Completer<Delay?>>{};
        when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer(
          (invocation) => answers
              .putIfAbsent(
                invocation.positionalArguments[1] as String,
                Completer<Delay?>.new,
              )
              .future,
        );
        final container = _delayContainer(buildContainer);
        final proxies = List.generate(
          maxConcurrentDelayTests + 1,
          (index) => Proxy(name: 'HK-$index', type: 'ss'),
        );
        DelayTestPhase? phaseOf(int index) => container.read(
          pendingDelayTestsProvider,
        )[delayTestKey(_testUrl, 'HK-$index')];

        final run = actionOf(container).delayTest(proxies);

        expect(phaseOf(0), DelayTestPhase.running);
        expect(phaseOf(maxConcurrentDelayTests - 1), DelayTestPhase.running);
        expect(phaseOf(maxConcurrentDelayTests), DelayTestPhase.queued);

        answers['HK-0']!.complete(null);
        await Future<void>.delayed(renderThrottleDuration * 2);

        expect(phaseOf(0), isNull);
        expect(phaseOf(maxConcurrentDelayTests), DelayTestPhase.running);

        for (final answer in answers.values) {
          if (!answer.isCompleted) {
            answer.complete(null);
          }
        }
        await run;

        expect(container.read(pendingDelayTestsProvider), isEmpty);
      },
    );

    test('probes a node that appears twice only once', () async {
      when(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).thenAnswer(
        (_) async => const Delay(name: 'HK-01', url: _testUrl, value: 10),
      );
      final container = _delayContainer(buildContainer);

      await actionOf(container).delayTest(const [_proxy, _proxy]);

      verify(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).called(1);
    });

    test('passes the delay test timeout setting to the core', () async {
      when(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).thenAnswer(
        (_) async => const Delay(name: 'HK-01', url: _testUrl, value: 10),
      );
      final container = _delayContainer(buildContainer);
      container
          .read(appSettingProvider.notifier)
          .update((state) => state.copyWith(delayTestTimeout: 2000));

      await actionOf(container).delayTest(const [_proxy]);

      verify(
        () => core.asyncTestDelay(
          _testUrl,
          'HK-01',
          const Duration(milliseconds: 2000),
        ),
      ).called(1);
    });

    test('testing groups probes a shared node once per test URL', () async {
      const otherUrl = 'http://other.test';
      when(() => core.asyncTestDelay(any(), any(), any())).thenAnswer(
        (invocation) async => Delay(
          url: invocation.positionalArguments[0] as String,
          name: invocation.positionalArguments[1] as String,
          value: 10,
        ),
      );
      final container = _delayContainer(buildContainer);
      final before = container.read(sortNumProvider);

      await actionOf(container).delayTestGroups([
        _group('A', const [_proxy]),
        _group('B', const [_proxy, Proxy(name: 'HK-02', type: 'ss')]),
        const Group(
          type: GroupType.URLTest,
          name: 'C',
          testUrl: otherUrl,
          all: [_proxy],
        ),
      ]);

      verify(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).called(1);
      verify(() => core.asyncTestDelay(_testUrl, 'HK-02', any())).called(1);
      verify(() => core.asyncTestDelay(otherUrl, 'HK-01', any())).called(1);
      expect(container.read(sortNumProvider), before + 1);
    });

    test(
      'testing a page group probes the nodes the timeout filter hides',
      () async {
        when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer(
          (invocation) async => Delay(
            name: invocation.positionalArguments[1] as String,
            url: _testUrl,
            value: 10,
          ),
        );
        final container = _delayContainer(buildContainer);
        container
            .read(groupsProvider.notifier)
            .update(
              (_) => [
                _group('Proxy', const [
                  _proxy,
                  Proxy(name: 'HK-02', type: 'ss'),
                  Proxy(name: 'JP-01', type: 'ss'),
                ]),
              ],
            );
        container
            .read(delayDataSourceProvider.notifier)
            .setDelay(const Delay(url: _testUrl, name: 'HK-02', value: -1));
        container
            .read(proxiesStyleSettingProvider.notifier)
            .update((state) => state.copyWith(hideTimeoutProxies: true));
        container.read(queryProvider(QueryTag.proxies).notifier).value = 'HK';

        await actionOf(container).delayTestPageGroup('Proxy');

        verify(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).called(1);
        verify(() => core.asyncTestDelay(_testUrl, 'HK-02', any())).called(1);
        verifyNever(() => core.asyncTestDelay(_testUrl, 'JP-01', any()));
      },
    );

    test(
      'a group tested away from the proxies page ignores its search',
      () async {
        when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer(
          (invocation) async => Delay(
            name: invocation.positionalArguments[1] as String,
            url: _testUrl,
            value: 10,
          ),
        );
        final container = _delayContainer(buildContainer);
        container
            .read(groupsProvider.notifier)
            .update(
              (_) => [
                _group('Proxy', const [
                  _proxy,
                  Proxy(name: 'JP-01', type: 'ss'),
                ]),
              ],
            );
        container.listen(queryProvider(QueryTag.proxies), (_, _) {});
        container.read(queryProvider(QueryTag.proxies).notifier).value = 'HK';

        await actionOf(
          container,
        ).delayTestPageGroup('Proxy', matchSearch: false);

        verify(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).called(1);
        verify(() => core.asyncTestDelay(_testUrl, 'JP-01', any())).called(1);
      },
    );

    test('a page group holds its testing mark until the run settles', () async {
      final release = Completer<Delay?>();
      when(
        () => core.asyncTestDelay(_testUrl, 'HK-01', any()),
      ).thenAnswer((_) => release.future);
      final container = _delayContainer(buildContainer);
      container
          .read(groupsProvider.notifier)
          .update(
            (_) => [
              _group('Proxy', const [_proxy]),
            ],
          );

      final run = actionOf(container).delayTestPageGroup('Proxy');
      await actionOf(container).delayTestPageGroup('Proxy');

      expect(container.read(delayTestingGroupsProvider), {'Proxy'});
      release.completeError(
        const CoreMethodException(code: 'internal_error', message: 'boom'),
      );
      await run;

      verify(() => core.asyncTestDelay(_testUrl, 'HK-01', any())).called(1);
      expect(container.read(delayTestingGroupsProvider), isEmpty);
    });

    test('stops the run once the transport is gone', () async {
      var calls = 0;
      when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer((
        _,
      ) async {
        calls++;
        throw const CoreMethodException(
          code: 'transport_disconnected',
          message: 'the Core is gone',
        );
      });
      final container = _delayContainer(buildContainer);
      final proxies = List.generate(
        maxConcurrentDelayTests * 3,
        (index) => Proxy(name: 'HK-$index', type: 'ss'),
      );

      await actionOf(container).delayTest(proxies);

      expect(calls, lessThanOrEqualTo(maxConcurrentDelayTests));
      expect(calls, lessThan(proxies.length));
      expect(container.read(delayDataSourceProvider), isEmpty);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('stops the run once a Core goes silent past the RPC guard', () async {
      var calls = 0;
      when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer((
        _,
      ) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return null;
      });
      final container = _delayContainer(buildContainer);
      actionOf(container).silentCoreAfter = const Duration(milliseconds: 10);
      final proxies = List.generate(
        maxConcurrentDelayTests * 3,
        (index) => Proxy(name: 'HK-$index', type: 'ss'),
      );

      await actionOf(container).delayTest(proxies);

      expect(calls, maxConcurrentDelayTests);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('a proxy that answers nothing leaves the rest of the run', () async {
      var calls = 0;
      when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer((
        invocation,
      ) async {
        calls++;
        final name = invocation.positionalArguments[1] as String;
        if (name == 'HK-1') {
          return null;
        }
        return Delay(name: name, url: _testUrl, value: 10);
      });
      final container = _delayContainer(buildContainer);
      final proxies = List.generate(
        8,
        (index) => Proxy(name: 'HK-$index', type: 'ss'),
      );

      await actionOf(container).delayTest(proxies);

      expect(calls, proxies.length);
      final delays = container.read(delayDataSourceProvider)[_testUrl];
      expect(delays?.length, proxies.length - 1);
      expect(delays?['HK-1'], isNull);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('a proxy that fails leaves the rest of the run', () async {
      var calls = 0;
      when(() => core.asyncTestDelay(_testUrl, any(), any())).thenAnswer((
        invocation,
      ) async {
        calls++;
        final name = invocation.positionalArguments[1] as String;
        if (name == 'HK-1') {
          throw const CoreMethodException(
            code: 'internal_error',
            message: 'internal panic',
          );
        }
        return Delay(name: name, url: _testUrl, value: 10);
      });
      final container = _delayContainer(buildContainer);
      final proxies = List.generate(
        8,
        (index) => Proxy(name: 'HK-$index', type: 'ss'),
      );

      await actionOf(container).delayTest(proxies);

      expect(calls, proxies.length);
      final delays = container.read(delayDataSourceProvider)[_testUrl];
      expect(delays?.length, proxies.length - 1);
      expect(delays?['HK-1'], isNull);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });

    test('drops every spinner when the Core goes away mid-run', () async {
      final release = Completer<Delay?>();
      when(
        () => core.asyncTestDelay(_testUrl, any(), any()),
      ).thenAnswer((_) => release.future);
      final container = _delayContainer(buildContainer);
      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;

      final run = actionOf(
        container,
      ).delayTest(const [_proxy, Proxy(name: 'HK-02', type: 'ss')]);
      await Future<void>.delayed(Duration.zero);
      expect(container.read(pendingDelayTestsProvider), isNotEmpty);

      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;
      expect(container.read(pendingDelayTestsProvider), isEmpty);

      release.complete(const Delay(name: 'HK-01', url: _testUrl, value: 10));
      await run;

      expect(container.read(delayDataSourceProvider), isEmpty);
      expect(container.read(pendingDelayTestsProvider), isEmpty);
    });
  });

  group('updateProvider', () {
    test(
      'stores the refreshed provider and clears the updating flag',
      () async {
        final refreshed = _provider('geo', count: 5);
        final release = Completer<String>();
        when(
          () => core.updateExternalProvider('geo'),
        ).thenAnswer((_) => release.future);
        when(
          () => core.getExternalProvider('geo'),
        ).thenAnswer((_) async => refreshed);
        final container = buildContainer();
        container.read(providersProvider.notifier).value = [_provider('geo')];

        final update = actionOf(
          container,
        ).updateProvider(_provider('geo'), showLoading: true);

        expect(container.read(isUpdatingProvider('provider_geo')), isTrue);

        release.complete('');
        final message = await update;

        expect(message, isEmpty);
        expect(container.read(providersProvider), [refreshed]);
        expect(container.read(isUpdatingProvider('provider_geo')), isFalse);
      },
    );

    testWidgets('the stale sweep does not interrupt the provider update', (
      tester,
    ) async {
      final refreshed = _provider('geo', count: 8);
      final release = Completer<String>();
      when(
        () => core.updateExternalProvider('geo'),
      ).thenAnswer((_) => release.future);
      when(
        () => core.getExternalProvider('geo'),
      ).thenAnswer((_) async => refreshed);
      final container = buildContainer();
      container.read(updatingActionProvider.notifier);
      container.read(providersProvider.notifier).value = [_provider('geo')];

      final update = actionOf(
        container,
      ).updateProvider(_provider('geo'), showLoading: true);

      await tester.pump(updatingStaleTimeout + updatingSweepInterval);

      expect(container.read(isUpdatingProvider('provider_geo')), isFalse);

      release.complete('');

      expect(await update, isEmpty);
      expect(container.read(providersProvider), [refreshed]);

      await tester.pump(Duration.zero);
    });

    testWidgets('a core disconnect clears the provider updating state', (
      tester,
    ) async {
      final release = Completer<String>();
      when(
        () => core.updateExternalProvider('geo'),
      ).thenAnswer((_) => release.future);
      when(
        () => core.getExternalProvider('geo'),
      ).thenAnswer((_) async => _provider('geo'));
      final container = buildContainer();
      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;

      final update = actionOf(
        container,
      ).updateProvider(_provider('geo'), showLoading: true);

      expect(container.read(isUpdatingProvider('provider_geo')), isTrue);

      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;
      await tester.pump();

      expect(container.read(isUpdatingProvider('provider_geo')), isFalse);

      release.complete('');
      await update;
      await tester.pump(Duration.zero);
    });

    test('returns the core message without storing a provider', () async {
      when(
        () => core.updateExternalProvider('geo'),
      ).thenAnswer((_) async => 'update failed');
      final container = buildContainer();

      final message = await actionOf(
        container,
      ).updateProvider(_provider('geo'), showLoading: true);

      expect(message, 'update failed');
      expect(container.read(providersProvider), isEmpty);
      expect(container.read(isUpdatingProvider('provider_geo')), isFalse);
      verifyNever(() => core.getExternalProvider(any()));
    });

    test('clears the updating flag when core throws', () async {
      when(
        () => core.updateExternalProvider('geo'),
      ).thenThrow(StateError('boom'));
      final container = buildContainer();

      await expectLater(
        actionOf(container).updateProvider(_provider('geo'), showLoading: true),
        throwsStateError,
      );

      expect(container.read(isUpdatingProvider('provider_geo')), isFalse);
    });
  });

  group('refreshRuleProviders', () {
    ExternalProvider provider(
      String name, {
      String type = 'Rule',
      String vehicleType = 'HTTP',
      DateTime? updateAt,
    }) => ExternalProvider(
      name: name,
      type: type,
      count: 1,
      vehicleType: vehicleType,
      updateAt: updateAt ?? DateTime.utc(2026),
    );

    test('asks again for remote rule sets the apply did not just fetch, '
        'and one failing leaves the rest', () async {
      when(() => core.getExternalProviders()).thenAnswer(
        (_) async => [
          provider('geosite'),
          provider('broken'),
          provider('fresh', updateAt: DateTime.now()),
          provider('nodes', type: 'Proxy'),
          provider('local', vehicleType: 'File'),
        ],
      );
      when(
        () => core.updateExternalProvider(any()),
      ).thenAnswer((_) async => '');
      when(
        () => core.updateExternalProvider('broken'),
      ).thenThrow(StateError('boom'));
      when(
        () => core.getExternalProvider(any()),
      ).thenAnswer((_) async => provider('geosite'));
      final container = buildContainer();

      await actionOf(container).refreshRuleProviders();

      final asked = verify(
        () => core.updateExternalProvider(captureAny()),
      ).captured;
      expect(asked, unorderedEquals(['geosite', 'broken']));
    });

    test('a Core that cannot list its providers is left alone', () async {
      when(() => core.getExternalProviders()).thenThrow(StateError('gone'));
      final container = buildContainer();

      await actionOf(container).refreshRuleProviders();

      verifyNever(() => core.updateExternalProvider(any()));
    });
  });

  group('sideLoadExternalProvider', () {
    test('stores the provider after a successful side load', () async {
      final refreshed = _provider('rules', count: 3);
      final release = Completer<String>();
      when(
        () => core.sideLoadExternalProvider(
          providerName: 'rules',
          path: '',
          type: 'Proxy',
          data: 'payload',
        ),
      ).thenAnswer((_) => release.future);
      when(
        () => core.getExternalProvider('rules'),
      ).thenAnswer((_) async => refreshed);
      final container = buildContainer();
      container.read(providersProvider.notifier).value = [_provider('rules')];

      final sideLoad = actionOf(container).sideLoadExternalProvider(
        _provider('rules'),
        'payload',
        showLoading: true,
      );

      expect(container.read(isUpdatingProvider('provider_rules')), isTrue);

      release.complete('');
      final message = await sideLoad;

      expect(message, isEmpty);
      expect(container.read(providersProvider), [refreshed]);
      expect(container.read(isUpdatingProvider('provider_rules')), isFalse);
    });

    test('surfaces the core message and skips the refresh', () async {
      when(
        () => core.sideLoadExternalProvider(
          providerName: 'rules',
          path: any(named: 'path'),
          type: any(named: 'type'),
          data: 'bad',
        ),
      ).thenAnswer((_) async => 'invalid payload');
      final container = buildContainer();

      final message = await actionOf(
        container,
      ).sideLoadExternalProvider(_provider('rules'), 'bad');

      expect(message, 'invalid payload');
      verifyNever(() => core.getExternalProvider(any()));
    });
  });

  group('addToLocalProxies', () {
    const hongKong = CustomProxy(
      id: 5,
      definition: {'name': 'HK', 'type': 'ss', 'server': 'hk.example.com'},
    );

    late db.Database testDatabase;

    setUp(() async {
      testDatabase = db.Database(NativeDatabase.memory());
      db.database = testDatabase;
      await testDatabase.customProxies.put(hongKong.toCompanion('a0'));
    });

    tearDown(() => testDatabase.close());

    test(
      'adds the running proxy after the app proxies, without its dialer',
      () async {
        when(() => core.getProxyDefinition('SG')).thenAnswer(
          (_) async => {
            'name': 'SG',
            'type': 'ss',
            'server': 'sg.example.com',
            'dialer-proxy': 'Relay',
          },
        );

        await actionOf(buildContainer()).addToLocalProxies('SG');

        final proxies = await testDatabase.customProxiesDao.query().get();
        expect([for (final proxy in proxies) proxy.name], ['HK', 'SG']);
        expect(proxies.last.definition, {
          'name': 'SG',
          'type': 'ss',
          'server': 'sg.example.com',
        });
      },
    );

    test('adds nothing for a proxy an app proxy already holds', () async {
      when(
        () => core.getProxyDefinition('Hong Kong'),
      ).thenAnswer((_) async => {...hongKong.definition, 'name': 'Hong Kong'});

      await actionOf(buildContainer()).addToLocalProxies('Hong Kong');

      expect(await testDatabase.customProxiesDao.query().get(), [
        hongKong.copyWith(order: 'a0'),
      ]);
    });

    test('names a proxy the running config does not define', () async {
      when(() => core.getProxyDefinition('Gone')).thenAnswer((_) async => null);

      await expectLater(
        actionOf(buildContainer()).addToLocalProxies('Gone'),
        throwsA(
          isA<MessageException>().having(
            (error) => error.message,
            'message',
            currentAppLocalizations.customIssueMissingProxies('Gone'),
          ),
        ),
      );
    });
  });

  group('current profile mutations', () {
    test('updateCurrentGroupName writes the new group onto the profile', () {
      final profile = Profile.normal(label: 'p');
      final container = buildContainer(profile: profile);

      actionOf(container).updateCurrentGroupName('Proxy');

      expect(container.read(profilesProvider).single.currentGroupName, 'Proxy');
    });

    test('updateCurrentGroupName is a no-op for the same group', () {
      final profile = Profile.normal(
        label: 'p',
      ).copyWith(currentGroupName: 'Proxy');
      final container = buildContainer(profile: profile);

      actionOf(container).updateCurrentGroupName('Proxy');

      expect(container.read(profilesProvider).single, same(profile));
    });

    test('updateCurrentUnfoldSet is a no-op without a current profile', () {
      final container = buildContainer();

      expect(
        () => actionOf(container).updateCurrentUnfoldSet({'Proxy'}),
        returnsNormally,
      );
      expect(container.read(profilesProvider), isEmpty);
    });

    test('updateCurrentUnfoldSet stores the set on the current profile', () {
      final profile = Profile.normal(label: 'p');
      final container = buildContainer(profile: profile);

      actionOf(container).updateCurrentUnfoldSet({'Proxy', 'Auto'});

      expect(container.read(profilesProvider).single.unfoldSet, {
        'Proxy',
        'Auto',
      });
    });
  });
}
