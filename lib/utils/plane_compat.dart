/// Adapts responses of current Plane servers (v0.2x - v1.x) to the shapes the
/// screens of this app were written for.
///
/// The app reads API responses as plain maps. Over time the Plane API
/// replaced nested objects with ids (`state_detail` -> `state_id`,
/// `assignee_details` -> `assignee_ids`, project members' `member` object ->
/// user id), paginated and re-grouped issue lists, and dropped fields such as
/// a project's `is_member`, `emoji` and `icon_prop`. The helpers below fill the
/// legacy keys from the new ones (and from lookups of states, labels, users and
/// projects already loaded by the providers), so a missing field does not end
/// up as `null` where a widget expects a bool, a map or a list.
library plane_compat;

import 'package:dio/dio.dart';

class PlaneCompat {
  PlaneCompat._();

  /// Lookups filled by the providers as data is loaded.
  static final Map<String, Map<String, dynamic>> projects = {};
  static final Map<String, Map<String, dynamic>> states = {};
  static final Map<String, Map<String, dynamic>> labels = {};
  static final Map<String, Map<String, dynamic>> users = {};

  static void clear() {
    projects.clear();
    states.clear();
    labels.clear();
    users.clear();
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List _list(dynamic value) => value is List ? value : const [];

  // ---------------------------------------------------------------- lookups

  static void rememberStates(dynamic data) {
    for (final state in statesList(data)) {
      if (state['id'] != null) states[state['id'].toString()] = state;
    }
  }

  static void rememberLabels(dynamic data) {
    for (final label in _list(data)) {
      if (label is Map && label['id'] != null) {
        labels[label['id'].toString()] = Map<String, dynamic>.from(label);
      }
    }
  }

  static void rememberUser(dynamic user) {
    if (user is Map && user['id'] != null) {
      final id = user['id'].toString();
      users[id] = {...?users[id], ...Map<String, dynamic>.from(user)};
    }
  }

  /// Workspace or project member rows (`{member: {...} | "<id>", role}`).
  static void rememberMembers(dynamic data) {
    for (final row in _list(data)) {
      if (row is Map) rememberUser(row['member']);
    }
  }

  // ----------------------------------------------------------------- states

  /// States come as a plain list on current servers (grouped only with
  /// `?grouped=true`) and as `{group: [states]}` on old ones.
  static List<Map<String, dynamic>> statesList(dynamic data) {
    if (data is List) {
      return data.whereType<Map>().map(Map<String, dynamic>.from).toList();
    }
    if (data is Map) {
      return data.values
          .expand((v) => _list(v))
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
    }
    return [];
  }

  /// `{group: [states]}`, the shape the app's state screens use.
  static Map<String, dynamic> statesByGroup(dynamic data) {
    if (data is Map && data.values.every((v) => v is List)) {
      return Map<String, dynamic>.from(data);
    }
    final grouped = <String, dynamic>{};
    for (final state in statesList(data)) {
      final group = (state['group'] ?? 'backlog').toString();
      (grouped[group] ??= <dynamic>[]).add(state);
    }
    return grouped;
  }

  // --------------------------------------------------------------- projects

  /// Fills `is_member`, `is_favorite`, `emoji`, `icon_prop`, `total_members`
  /// and other keys read by the project screens.
  static Map<String, dynamic> project(dynamic raw) {
    final p = _map(raw);
    p['is_member'] = p['is_member'] is bool
        ? p['is_member']
        : (p['member_role'] != null || p['role'] != null);
    p['is_favorite'] = p['is_favorite'] == true;
    final members = p['members'];
    p['total_members'] ??= members is List ? members.length : 0;
    p['total_cycles'] ??= 0;
    p['total_modules'] ??= 0;
    p['created_at'] ??= DateTime.now().toIso8601String();
    p['name'] ??= '';
    p['identifier'] ??= '';
    p['description'] ??= '';
    p['network'] ??= 2;
    p['archive_in'] ??= 0;
    p['close_in'] ??= 0;

    final logo = _map(p['logo_props']);
    if (p['emoji'] == null && p['icon_prop'] == null && logo.isNotEmpty) {
      if (logo['in_use'] == 'emoji') {
        // Web stores the code point(s) in decimal, e.g. "128640" or
        // "128104-8205-128187"; the app renders a single code point.
        final value = _map(logo['emoji'])['value']?.toString() ?? '';
        final first = value.split('-').first;
        if (int.tryParse(first) != null) p['emoji'] = first;
      } else if (logo['in_use'] == 'icon') {
        final icon = _map(logo['icon']);
        if (icon['name'] != null) {
          p['icon_prop'] = {'name': icon['name'], 'color': icon['color']};
        }
      }
    }
    if (p['icon_prop'] is! Map) p['icon_prop'] = null;
    if (p['id'] != null) projects[p['id'].toString()] = p;
    return p;
  }

  static List<Map<String, dynamic>> projectList(dynamic data) {
    final list =
        data is Map && data['results'] is List ? data['results'] : data;
    return _list(list).whereType<Map>().map(project).toList();
  }

  /// `logo_props` for a new or edited project, from the app's emoji/icon.
  static Map<String, dynamic> logoProps({String? emoji, Map? iconProp}) {
    if (iconProp != null && iconProp['name'] != null) {
      return {
        'in_use': 'icon',
        'icon': {'name': iconProp['name'], 'color': iconProp['color']},
      };
    }
    if (emoji != null && emoji.isNotEmpty) {
      return {
        'in_use': 'emoji',
        'emoji': {'value': emoji},
      };
    }
    return {};
  }

  // ---------------------------------------------------------------- members

  /// Project / workspace member row with `member` as a user map (current
  /// servers return only the user id for project members).
  static Map<String, dynamic> member(dynamic raw) {
    final m = _map(raw);
    final member = m['member'];
    if (member is Map) {
      rememberUser(member);
      m['member'] = _user(member);
    } else if (member != null) {
      m['member'] = _user(users[member.toString()] ?? {'id': member});
    } else {
      m['member'] = _user({'id': m['member_id']});
    }
    m['role'] ??= m['original_role'] ?? 5;
    return m;
  }

  static List<Map<String, dynamic>> memberList(dynamic data) =>
      _list(data).whereType<Map>().map(member).toList();

  static Map<String, dynamic> _user(Map raw) {
    final u = Map<String, dynamic>.from(raw);
    u['display_name'] ??= u['first_name'] ?? u['email'] ?? '';
    u['first_name'] ??= u['display_name'] ?? '';
    u['last_name'] ??= '';
    u['email'] ??= '';
    if ((u['avatar'] == null || u['avatar'] == '') && u['avatar_url'] != null) {
      u['avatar'] = u['avatar_url'];
    }
    u['avatar'] ??= '';
    return u;
  }

  static Map<String, dynamic> userById(dynamic id) =>
      _user(users[id?.toString()] ?? {'id': id});

  // ----------------------------------------------------------------- issues

  /// Flattens any issue list response: a plain list, a paginated response
  /// (`{results: [...]}`), a grouped paginated response
  /// (`{results: {group: {results: [...]}}}`) or a legacy `{group: [...]}`.
  static List<Map<String, dynamic>> issuesFromResponse(dynamic data) {
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    void add(dynamic issue) {
      if (issue is! Map) return;
      final id = issue['id']?.toString();
      if (id != null && !seen.add(id)) return;
      out.add(Map<String, dynamic>.from(issue));
    }

    void walk(dynamic node) {
      if (node is List) {
        node.forEach(add);
      } else if (node is Map) {
        if (node.containsKey('results')) {
          walk(node['results']);
        } else if (node.containsKey('id') && node.containsKey('name')) {
          add(node);
        } else {
          node.values.forEach(walk);
        }
      }
    }

    walk(data);
    return out;
  }

  /// Pagination cursor of a paginated response, or null on the last page.
  static String? nextCursor(dynamic data) {
    if (data is Map &&
        data['next_page_results'] == true &&
        data['next_cursor'] != null) {
      return data['next_cursor'].toString();
    }
    return null;
  }

  /// Adds the legacy keys of an issue (`state`, `state_detail`, `assignees`,
  /// `assignee_details`, `labels`, `label_details`, `project`,
  /// `project_detail`, ...) from the ids current servers return.
  static Map<String, dynamic> issue(dynamic raw) {
    final i = _map(raw);

    final projectId = (i['project_id'] ?? _idOf(i['project']))?.toString();
    i['project_id'] = projectId;
    i['project'] = projectId;
    final project = _map(i['project_detail']).isNotEmpty
        ? _map(i['project_detail'])
        : _map(projects[projectId]);
    i['project_detail'] = {
      ...project,
      'id': project['id'] ?? projectId,
      'identifier': project['identifier'] ?? '',
      'name': project['name'] ?? '',
    };

    final stateId = (i['state_id'] ?? _idOf(i['state']))?.toString();
    i['state_id'] = stateId;
    i['state'] = stateId;
    final state = _map(i['state_detail']).isNotEmpty
        ? _map(i['state_detail'])
        : _map(states[stateId]);
    final group = state['group'] ?? i['state__group'] ?? i['state_group'];
    i['state_detail'] = {
      ...state,
      'id': state['id'] ?? stateId,
      'name': state['name'] ?? '',
      'group': group ?? 'backlog',
      'color': state['color'] ?? '#858E96',
    };
    i['state_group'] = group ?? 'backlog';

    final assigneeIds = _ids(i['assignee_ids'] ?? i['assignees']);
    i['assignee_ids'] = assigneeIds;
    i['assignees'] = assigneeIds;
    if (i['assignee_details'] is! List ||
        (i['assignee_details'] as List).length != assigneeIds.length) {
      i['assignee_details'] = assigneeIds.map(userById).toList();
    }

    final labelIds = _ids(i['label_ids'] ?? i['labels']);
    i['label_ids'] = labelIds;
    i['labels'] = labelIds;
    if (i['label_details'] is! List ||
        (i['label_details'] as List).length != labelIds.length) {
      i['label_details'] = labelIds
          .map((id) => {
                'id': id,
                'name': '',
                'color': '#858E96',
                ...?labels[id],
              })
          .toList();
    }

    i['parent'] ??= i['parent_id'];
    i['created_by'] = _idOf(i['created_by']);
    i['priority'] ??= 'none';
    i['sequence_id'] ??= 0;
    i['name'] ??= '';
    i['sub_issues_count'] ??= 0;
    i['link_count'] ??= 0;
    i['attachment_count'] ??= 0;
    i['blocked_issues'] ??= [];
    i['blocker_issues'] ??= [];
    i['issue_link'] ??= [];
    i['issue_attachment'] ??= [];
    i['issue_reactions'] ??= [];
    return i;
  }

  static List<Map<String, dynamic>> issueList(dynamic data) =>
      issuesFromResponse(data).map(issue).toList();

  static dynamic _idOf(dynamic value) => value is Map ? value['id'] : value;

  static List<String> _ids(dynamic value) => _list(value)
      .map((e) => _idOf(e))
      .where((e) => e != null)
      .map((e) => e.toString())
      .toList();

  /// Groups issues like the old `group_by` responses did:
  /// `{groupKey: [issues]}`. [groupBy] uses the app's names: `state`,
  /// `state_detail.group`, `priority`, `labels`, `assignees`, `created_by`,
  /// `project` or `none`. Issues without a label/assignee go to `None`.
  static Map<String, List> groupIssues(List issues, String groupBy) {
    final grouped = <String, List>{};
    void put(String key, dynamic issue) => (grouped[key] ??= []).add(issue);
    for (final raw in issues) {
      final i =
          raw is Map && raw.containsKey('state_detail') ? raw : issue(raw);
      switch (groupBy) {
        case 'none':
          put('All Issues', i);
          break;
        case 'state':
          put('${i['state']}', i);
          break;
        case 'state_detail.group':
          put('${i['state_group']}', i);
          break;
        case 'priority':
          put('${i['priority'] ?? 'none'}', i);
          break;
        case 'project':
          put('${i['project']}', i);
          break;
        case 'created_by':
          put('${i['created_by']}', i);
          break;
        case 'labels':
        case 'assignees':
          final ids = _list(i[groupBy]);
          if (ids.isEmpty) {
            put('None', i);
          } else {
            for (final id in ids) {
              put('$id', i);
            }
          }
          break;
        default:
          put('${i['state']}', i);
      }
    }
    return grouped;
  }

  /// Removes the `group_by` and `type` query parameters that current servers
  /// reject or interpret differently, and asks for the largest page.
  static String ungroupedIssuesUrl(String url) {
    final uri = Uri.parse(url);
    final params = Map<String, String>.from(uri.queryParameters)
      ..remove('group_by')
      ..remove('sub_group_by');
    if (params['type'] == 'all') params.remove('type');
    // The order_by "manual" placeholder is not an issue field.
    if (params['order_by'] == 'manual') params['order_by'] = 'sort_order';
    params['per_page'] = '1000';
    return uri
        .replace(queryParameters: params.isEmpty ? null : params)
        .toString();
  }

  // ---------------------------------------------------------- notifications

  /// Notification `type` filter names of current servers.
  static String notificationType(String type) =>
      type == 'watching' ? 'subscribed' : type;

  /// Unread counts: `{total_unread_notifications_count: n, ...}` on current
  /// servers, `{created_issues, my_issues, watching_issues}` on old ones.
  static int unreadCount(dynamic data) {
    final d = _map(data);
    if (d['total_unread_notifications_count'] is num) {
      return (d['total_unread_notifications_count'] as num).toInt();
    }
    int n(String k) => d[k] is num ? (d[k] as num).toInt() : 0;
    return n('created_issues') + n('my_issues') + n('watching_issues');
  }

  static List<Map<String, dynamic>> notificationList(dynamic data) {
    final list =
        data is Map && data['results'] is List ? data['results'] : data;
    return _list(list).whereType<Map>().map((raw) {
      final n = Map<String, dynamic>.from(raw);
      final d = _map(n['data']);
      d['issue'] = {
        'id': n['entity_identifier'],
        'name': '',
        'identifier': '',
        'sequence_id': '',
        ..._map(d['issue']),
      };
      d['issue_activity'] = {
        'field': '',
        'new_value': '',
        'old_value': '',
        ..._map(d['issue_activity']),
      };
      n['data'] = d;
      n['triggered_by_details'] = _user(_map(n['triggered_by_details']));
      n['project'] = _idOf(n['project']);
      n['title'] ??= '';
      return n;
    }).toList();
  }

  // ----------------------------------------------------------------- errors

  /// Short readable reason of a failed request: the server's error
  /// (`{"error": ...}`, `{"detail": ...}` or field errors like
  /// `{"name": ["PROJECT_NAME_ALREADY_EXIST"]}`), else the status and path.
  static String errorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      String? text;
      if (data is Map) {
        final direct = data['error'] ?? data['detail'] ?? data['message'];
        if (direct != null) {
          text = direct.toString();
        } else if (data.isNotEmpty) {
          text = data.entries.map((e) {
            final v = e.value is List ? (e.value as List).join(', ') : e.value;
            return '${e.key}: $v';
          }).join('; ');
        }
      }
      final status = error.response?.statusCode;
      text ??= status != null
          ? 'HTTP $status on ${error.requestOptions.uri.path}'
          : (error.message ?? error.type.name);
      return _readable(text);
    }
    return _readable(error.toString());
  }

  static String _readable(String text) {
    // PROJECT_NAME_ALREADY_EXIST -> Project name already exist
    final t =
        text.replaceAllMapped(RegExp(r'\b[A-Z][A-Z0-9]*(_[A-Z0-9]+)+\b'), (m) {
      final s = m[0]!.replaceAll('_', ' ').toLowerCase();
      return s[0].toUpperCase() + s.substring(1);
    });
    return t.length > 200 ? '${t.substring(0, 200)}...' : t;
  }

  // -------------------------------------------------------------- estimates

  /// Display value of an issue's estimate point. Current servers store the
  /// point's id in `estimate_point`, older ones its key.
  static String estimateValue(
      List estimates, dynamic estimateId, dynamic point) {
    for (final estimate in estimates) {
      if (estimate is! Map || estimate['id'] != estimateId) continue;
      for (final p in _list(estimate['points'])) {
        if (p is Map &&
            (p['id']?.toString() == point?.toString() ||
                p['key']?.toString() == point?.toString())) {
          return '${p['value'] ?? ''}';
        }
      }
    }
    return 'Estimate';
  }
}
