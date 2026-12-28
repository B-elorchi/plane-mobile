import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plane/config/apis.dart';
import 'package:plane/config/config_variables.dart';
import 'package:plane/config/const.dart';
import 'package:plane/provider/issues_provider.dart';
import 'package:plane/provider/projects_provider.dart';
import 'package:plane/utils/enums.dart';
import 'package:plane/utils/plane_compat.dart';

// Response shapes below follow Plane v1.5.1 (makeplane/plane, apps/api):
// ProjectListSerializer, issue_on_results + the grouped/offset paginators,
// StateSerializer list, ProjectMemberRoleSerializer, NotificationSerializer.

Map<String, dynamic> _project(String id, String name,
        {int? role, Map? logo, bool favorite = false}) =>
    {
      'id': id,
      'name': name,
      'identifier': name.substring(0, 3).toUpperCase(),
      'is_favorite': favorite,
      'sort_order': null,
      'member_role': role,
      'anchor': null,
      'members': role == null ? [] : ['u1', 'u2'],
      'cover_image_url': null,
      'inbox_view': false,
      'next_work_item_sequence': 4,
      'created_at': '2026-11-02T10:00:00Z',
      'updated_at': '2026-11-02T10:00:00Z',
      'description': '',
      'network': 2,
      'workspace': 'w1',
      'project_lead': null,
      'default_assignee': null,
      'emoji': null,
      'icon_prop': null,
      'module_view': true,
      'cycle_view': true,
      'issue_views_view': true,
      'page_view': true,
      'logo_props': logo ?? {},
      'estimate': null,
      'archive_in': 0,
      'close_in': 0,
      'default_state': null,
      'archived_at': null,
    };

Map<String, dynamic> _issue(String id, int seq,
        {String state = 's1', List<String> assignees = const ['u1']}) =>
    {
      'id': id,
      'name': 'Issue $seq',
      'state_id': state,
      'sort_order': 65535.0,
      'completed_at': null,
      'estimate_point': null,
      'priority': seq.isEven ? 'high' : 'none',
      'start_date': null,
      'target_date': '2026-12-30',
      'sequence_id': seq,
      'project_id': 'p1',
      'parent_id': null,
      'cycle_id': null,
      'sub_issues_count': 0,
      'created_at': '2026-12-01T10:00:00Z',
      'updated_at': '2026-12-01T10:00:00Z',
      'created_by': 'u1',
      'updated_by': 'u1',
      'attachment_count': 0,
      'link_count': 0,
      'is_draft': false,
      'archived_at': null,
      'state__group': state == 's1' ? 'backlog' : 'started',
      'assignee_ids': assignees,
      'label_ids': ['l1'],
      'module_ids': [],
    };

Map<String, dynamic> _page(List results,
        {required int offset, bool more = false}) =>
    {
      'grouped_by': null,
      'sub_grouped_by': null,
      'total_count': 3,
      'next_cursor': '2:${offset + 1}:0',
      'prev_cursor': '2:${offset - 1}:1',
      'next_page_results': more,
      'prev_page_results': offset > 0,
      'count': results.length,
      'total_pages': 2,
      'total_results': 3,
      'extra_stats': null,
      'results': results,
    };

final List<Uri> requests = [];

Future<HttpServer> _fakePlane() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    requests.add(request.uri);
    final res = request.response..headers.contentType = ContentType.json;
    final path = request.uri.path;
    final q = request.uri.queryParameters;
    if (!(request.headers.value('cookie') ?? '').contains('session-id=s')) {
      res.statusCode = 403;
      res.write(jsonEncode(
          {'detail': 'Authentication credentials were not provided.'}));
    } else if (path == '/api/workspaces/w/projects/details/') {
      res.write(jsonEncode([
        _project('p1', 'Website', role: 20, favorite: true, logo: {
          'in_use': 'emoji',
          'emoji': {'value': '128640'},
        }),
        _project('p2', 'Mobile', role: 15, logo: {
          'in_use': 'icon',
          'icon': {'name': 'home', 'color': '#ff0000'},
        }),
        _project('p3', 'Secret ops'),
      ]));
    } else if (path == '/api/workspaces/w/projects/') {
      // The plain list lacks is_member / is_favorite on current servers.
      res.write(jsonEncode([
        {'id': 'p1', 'name': 'Website', 'member_role': 20}
      ]));
    } else if (path == '/api/workspaces/w/projects/p1/issues/') {
      if (q.containsKey('group_by') && q['group_by'] != 'state_id') {
        res.statusCode = 400;
        res.write(
            jsonEncode({'error': 'Invalid group_by field: ${q['group_by']}'}));
      } else if ((q['cursor'] ?? '').endsWith(':1:0')) {
        res.write(jsonEncode(_page([_issue('i3', 3, state: 's2')], offset: 1)));
      } else {
        res.write(jsonEncode(_page(
            [_issue('i1', 1), _issue('i2', 2, assignees: [])],
            offset: 0, more: true)));
      }
    } else if (path == '/api/workspaces/w/projects/p1/states/') {
      res.write(jsonEncode([
        {
          'id': 's1',
          'name': 'Backlog',
          'group': 'backlog',
          'color': '#aaa',
          'default': true,
          'project_id': 'p1',
          'sequence': 1
        },
        {
          'id': 's2',
          'name': 'In Progress',
          'group': 'started',
          'color': '#f80',
          'default': false,
          'project_id': 'p1',
          'sequence': 2
        },
      ]));
    } else if (path == '/api/workspaces/w/projects/p1/members/') {
      res.write(jsonEncode([
        {
          'id': 'm1',
          'member': 'u1',
          'role': 20,
          'original_role': 20,
          'created_at': '2026-11-02T10:00:00Z'
        },
      ]));
    } else {
      res.statusCode = 404;
      res.write(jsonEncode({'detail': 'Not found.'}));
    }
    await res.close();
  });
  return server;
}

void main() {
  late HttpServer server;

  setUpAll(() async {
    server = await _fakePlane();
    final base = 'http://127.0.0.1:${server.port}';
    dotenv.testLoad(fileInput: 'BASE_API=$base');
    APIs.baseApi = base;
    APIs.listProjectDetails = '$base/api/workspaces/\$SLUG/projects/details/';
    APIs.projectMembers =
        '$base/api/workspaces/\$SLUG/projects/\$PROJECTID/members/';
    APIs.orderByGroupByTypeIssues =
        '$base/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/?order_by=\$ORDERBY&group_by=\$GROUPBY&type=\$TYPE';
    Const.accessToken = 'session-id=s';
  });

  setUp(() {
    PlaneCompat.clear();
    requests.clear();
  });

  tearDownAll(() => server.close(force: true));

  group('projects', () {
    test('list comes from /projects/details/ with membership and icons',
        () async {
      final provider = ProjectsProvider(null);
      await provider.getProjects(slug: 'w');
      expect(provider.getProjectState, StateEnum.success);
      expect(requests.single.path, '/api/workspaces/w/projects/details/');

      final projects = provider.projects;
      expect(projects.map((p) => p['is_member']), [true, true, false]);
      expect(projects.map((p) => p['is_favorite']), [true, false, false]);
      expect(projects[0]['emoji'], '128640');
      expect(projects[1]['icon_prop'], {'name': 'home', 'color': '#ff0000'});
      expect(projects[0]['total_members'], 2);
      expect(provider.memberCount, 2);
      // Values the project screens use as bools/strings are never null.
      for (final p in projects) {
        expect(p['is_member'], isA<bool>());
        expect(p['is_favorite'], isA<bool>());
        expect(p['created_at'], isA<String>());
      }
    });

    test('project members get user details from workspace members', () async {
      PlaneCompat.rememberMembers([
        {
          'id': 'wm1',
          'role': 20,
          'member': {
            'id': 'u1',
            'display_name': 'ada',
            'first_name': 'Ada',
            'last_name': 'L',
            'email': 'a@b.co',
            'avatar_url': '/a.png'
          }
        },
      ]);
      final provider = ProjectsProvider(null);
      await provider.getProjectMembers(slug: 'w', projId: 'p1');
      expect(provider.projectMembersState, StateEnum.success);
      final member = provider.projectMembers.single['member'];
      expect(member['id'], 'u1');
      expect(member['display_name'], 'ada');
      expect(member['avatar'], '/a.png');
    });

    test('new project logo_props from the app emoji or icon', () {
      expect(PlaneCompat.logoProps(emoji: '128640'), {
        'in_use': 'emoji',
        'emoji': {'value': '128640'},
      });
      expect(
          PlaneCompat.logoProps(iconProp: {'name': 'home', 'color': '#f00'}), {
        'in_use': 'icon',
        'icon': {'name': 'home', 'color': '#f00'},
      });
    });
  });

  group('issues', () {
    test('list is fetched without group_by, across pages, with details',
        () async {
      PlaneCompat.project(_project('p1', 'Website', role: 20));
      PlaneCompat.rememberStates([
        {
          'id': 's1',
          'name': 'Backlog',
          'group': 'backlog',
          'color': '#aaa',
          'project_id': 'p1'
        },
      ]);
      PlaneCompat.rememberLabels([
        {'id': 'l1', 'name': 'bug', 'color': '#f00', 'project_id': 'p1'},
      ]);
      PlaneCompat.rememberUser({'id': 'u1', 'display_name': 'ada'});

      final url = APIs.orderByGroupByTypeIssues
          .replaceAll('\$SLUG', 'w')
          .replaceAll('\$PROJECTID', 'p1')
          .replaceAll('\$ORDERBY', 'manual')
          .replaceAll('\$GROUPBY', 'state')
          .replaceAll('\$TYPE', 'all');
      final issues = await IssuesProvider.fetchIssueList('$url&sub_issue=true');

      expect(issues.map((i) => i['id']), ['i1', 'i2', 'i3']);
      expect(requests, hasLength(2));
      for (final uri in requests) {
        expect(uri.queryParameters.containsKey('group_by'), isFalse);
        expect(uri.queryParameters['order_by'], 'sort_order');
        expect(uri.queryParameters['sub_issue'], 'true');
      }
      expect(requests[1].queryParameters['cursor'], '2:1:0');

      final first = issues.first;
      expect(first['project_detail']['identifier'], 'WEB');
      expect(first['state'], 's1');
      expect(first['state_detail']['name'], 'Backlog');
      expect(first['assignees'], ['u1']);
      expect(first['assignee_details'].single['display_name'], 'ada');
      expect(first['label_details'].single['name'], 'bug');
      // A state not loaded yet still has a group from state__group.
      expect(issues.last['state_group'], 'started');
      expect(issues.last['state_detail']['group'], 'started');
    });

    test('client side grouping matches the old group_by responses', () {
      final issues = PlaneCompat.issueList([
        _issue('i1', 1),
        _issue('i2', 2, state: 's2', assignees: []),
      ]);
      expect(PlaneCompat.groupIssues(issues, 'state').keys, ['s1', 's2']);
      expect(PlaneCompat.groupIssues(issues, 'state_detail.group').keys,
          ['backlog', 'started']);
      expect(
          PlaneCompat.groupIssues(issues, 'priority').keys, ['none', 'high']);
      expect(PlaneCompat.groupIssues(issues, 'assignees').keys, ['u1', 'None']);
      expect(PlaneCompat.groupIssues(issues, 'labels')['l1'], hasLength(2));
      expect(
          PlaneCompat.groupIssues(issues, 'none')['All Issues'], hasLength(2));
    });

    test('grouped paginated responses are flattened', () {
      final grouped = {
        'grouped_by': 'state_id',
        'results': {
          's1': {
            'results': [_issue('i1', 1)],
            'total_results': 1
          },
          's2': {
            'results': [_issue('i2', 2)],
            'total_results': 1
          },
        },
      };
      expect(PlaneCompat.issuesFromResponse(grouped).map((i) => i['id']),
          ['i1', 'i2']);
      // Legacy {group: [issues]} still works.
      expect(
          PlaneCompat.issuesFromResponse({
            's1': [_issue('i1', 1)]
          }).single['id'],
          'i1');
    });

    test('server rejects legacy group_by, so the URL must drop it', () {
      final url = PlaneCompat.ungroupedIssuesUrl(
          'https://x/api/workspaces/w/my-issues/?order_by=-created_at&group_by=state_detail.group&type=all&assignees=u1');
      final q = Uri.parse(url).queryParameters;
      expect(q.containsKey('group_by'), isFalse);
      expect(q.containsKey('type'), isFalse);
      expect(q['assignees'], 'u1');
      expect(q['per_page'], '1000');
    });

    test('states list becomes {group: [states]}', () {
      final grouped = PlaneCompat.statesByGroup([
        {'id': 's1', 'group': 'backlog'},
        {'id': 's2', 'group': 'started'},
        {'id': 's3', 'group': 'started'},
      ]);
      expect(grouped.keys, ['backlog', 'started']);
      expect(grouped['started'], hasLength(2));
    });

    test('estimate point id or key resolves to its value', () {
      final estimates = [
        {
          'id': 'e1',
          'points': [
            {'id': 'ep1', 'key': 1, 'value': '3'},
          ],
        },
      ];
      expect(PlaneCompat.estimateValue(estimates, 'e1', 'ep1'), '3');
      expect(PlaneCompat.estimateValue(estimates, 'e1', 1), '3');
      expect(PlaneCompat.estimateValue(estimates, 'e1', 'missing'), 'Estimate');
    });
  });

  group('home and notifications', () {
    test('unread count from the current /unread/ response', () {
      expect(
          PlaneCompat.unreadCount({
            'total_unread_notifications_count': 4,
            'mention_unread_notifications_count': 1,
          }),
          4);
      expect(
          PlaneCompat.unreadCount(
              {'created_issues': 1, 'my_issues': 2, 'watching_issues': 3}),
          6);
    });

    test('notifications keep the fields the list reads', () {
      final n = PlaneCompat.notificationList([
        {
          'id': 'n1',
          'title': null,
          'entity_identifier': 'i1',
          'project': 'p1',
          'triggered_by_details': {'id': 'u2', 'display_name': 'bob'},
          'data': {
            'issue': {
              'id': 'i1',
              'name': 'X',
              'identifier': 'WEB',
              'sequence_id': 1
            },
            'issue_activity': {'field': 'state', 'new_value': 'Done'},
          },
        }
      ]).single;
      expect(n['title'], '');
      expect(n['triggered_by_details']['email'], '');
      expect(n['data']['issue']['identifier'], 'WEB');
      expect(PlaneCompat.notificationType('watching'), 'subscribed');
    });

    test('request errors are readable', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/api/workspaces/w/projects/'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/workspaces/w/projects/'),
          statusCode: 400,
          data: {
            'name': ['PROJECT_NAME_ALREADY_EXIST']
          },
        ),
      );
      expect(PlaneCompat.errorMessage(e), 'name: Project name already exist');
    });

    test('web paths join without a missing or double slash', () {
      Config.webUrl = 'https://plane.example';
      expect(Config.webPath('w/projects/p1/issues/i1'),
          'https://plane.example/w/projects/p1/issues/i1');
      Config.webUrl = 'https://plane.example/';
      expect(Config.webPath('/w'), 'https://plane.example/w');
    });
  });
}
