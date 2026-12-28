import 'dart:convert';
import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:intl/intl.dart';
import 'package:plane/config/apis.dart';
import 'package:plane/services/dio_service.dart';
import 'package:plane/utils/custom_toast.dart';
import 'package:plane/utils/plane_compat.dart';
import 'package:plane/utils/theme_manager.dart';
import 'package:plane/widgets/custom_app_bar.dart';
import 'package:plane/widgets/custom_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plane/config/config_variables.dart';
import 'package:plane/provider/issues_provider.dart';
import 'package:plane/provider/my_issues_provider.dart';
import 'package:plane/utils/enums.dart';

import '../../../../../provider/cycles_provider.dart';
import '../../../../../provider/modules_provider.dart';
import '../../../../../provider/provider_list.dart';

enum PreviousScreen {
  myIssues,
  globalSearch,
  activity,
  notification,
  projectDetail,
  cycles,
  modules,
  views,
  userProfile,
  profileCreatedIssues,
  profileSubscribedIssues,
  profileAssingedIssues
}

// ignore: must_be_immutable
class IssueDetail extends ConsumerStatefulWidget {
  IssueDetail(
      {required this.from,
      required this.appBarTitle,
      this.projID,
      this.workspaceSlug,
      this.isArchive = false,
      required this.issueId,
      super.key});
  final String issueId;
  final PreviousScreen? from;
  String appBarTitle;
  final String? projID;
  final String? workspaceSlug;
  final bool isArchive;

  @override
  ConsumerState<IssueDetail> createState() => _IssueDetailState();
}

class _IssueDetailState extends ConsumerState<IssueDetail> {
  late String workspaceSlug;
  late String projID;
  late Ref reff;

  void _reloadPreviousScreen() {
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      switch (widget.from) {
        case PreviousScreen.myIssues:
          final MyIssuesProvider myIssuesProvider =
              ref.read(ProviderList.myIssuesProvider);
          myIssuesProvider.myIssuesFilterState = StateEnum.loading;
          myIssuesProvider.setState();
          break;
        case PreviousScreen.activity:
          final activityProv = ref.read(ProviderList.activityProvider);
          activityProv.getActivityState = StateEnum.loading;
          activityProv.setState();
          break;
        case PreviousScreen.projectDetail:
          final IssuesProvider issuesProvider =
              ref.read(ProviderList.issuesProvider);
          issuesProvider.orderByState = StateEnum.loading;
          issuesProvider.setsState();
          break;
        case PreviousScreen.cycles:
          final CyclesProvider cycleProvider =
              ref.read(ProviderList.cyclesProvider);
          cycleProvider.cyclesIssueState = StateEnum.loading;
          cycleProvider.setState();

          break;
        case PreviousScreen.modules:
          final ModuleProvider modulesProvider =
              ref.read(ProviderList.modulesProvider);
          modulesProvider.moduleIssueState = StateEnum.loading;
          modulesProvider.setState();
          break;
        case PreviousScreen.views:
          final IssuesProvider issuesProvider =
              ref.read(ProviderList.issuesProvider);
          issuesProvider.orderByState = StateEnum.loading;
          issuesProvider.setsState();
          break;
        default:
          break;
      }
    });
  }

  void _updatePreviousScreen() {
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      switch (widget.from) {
        case PreviousScreen.myIssues:
          reff.read(ProviderList.myIssuesProvider).filterIssues();
          break;
        case PreviousScreen.activity:
          final activityProv = reff.read(ProviderList.activityProvider);
          activityProv.getActivityState = StateEnum.loading;
          activityProv.setState();
          activityProv.getAcivity(slug: workspaceSlug);
          break;
        case PreviousScreen.projectDetail:
          reff.read(ProviderList.issuesProvider).filterIssues(
              slug: workspaceSlug,
              projID: projID,
              isArchived: widget.isArchive);
          break;
        case PreviousScreen.cycles:
          reff
              .read(ProviderList.cyclesProvider)
              .filterCycleIssues(slug: workspaceSlug, projectId: projID);
          break;
        case PreviousScreen.modules:
          reff
              .read(ProviderList.modulesProvider)
              .filterModuleIssues(slug: workspaceSlug, projectId: projID);
          break;
        case PreviousScreen.views:
          reff
              .read(ProviderList.issuesProvider)
              .filterIssues(slug: workspaceSlug, projID: projID);
          break;
        default:
          break;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    reff = ref.read(ProviderList.workspaceProvider).ref!;
    workspaceSlug = widget.workspaceSlug ??
        ref
            .read(ProviderList.workspaceProvider)
            .selectedWorkspace
            .workspaceSlug;
    projID = widget.projID ??
        ref.read(ProviderList.projectProvider).currentProject['id'];
    _reloadPreviousScreen();
  }

  @override
  void dispose() async {
    _updatePreviousScreen();
    super.dispose();
  }

  // Native details: the web app's issue page failed to load in the
  // Android WebView on current servers (net::ERR_HTTP_RESPONSE_CODE_FAILURE),
  // so the issue is read from the API instead.
  late Future<_IssueData> _future = _load();
  final TextEditingController _comment = TextEditingController();
  bool _sending = false;

  String get _issueUrl => APIs.issueDetails
      .replaceAll('\$SLUG', workspaceSlug)
      .replaceAll('\$PROJECTID', projID)
      .replaceAll('\$ISSUEID', widget.issueId);

  Future<dynamic> _get(String url) async => (await DioConfig().dioServe(
        hasAuth: true,
        url: url,
        hasBody: false,
        httpMethod: HttpMethod.get,
      ))
          .data;

  Future<_IssueData> _load() async {
    final project =
        '${APIs.baseApi}/api/workspaces/$workspaceSlug/projects/$projID';
    // States and labels of the issue's project, to show names and colors.
    await Future.wait([
      _get('$project/states/')
          .then(PlaneCompat.rememberStates)
          .catchError((e) => log('issue states: $e')),
      _get('$project/issue-labels/')
          .then(PlaneCompat.rememberLabels)
          .catchError((e) => log('issue labels: $e')),
    ]);
    dynamic raw;
    try {
      raw = await _get(widget.isArchive ? '${_issueUrl}archive/' : _issueUrl);
    } on DioException {
      if (widget.isArchive) rethrow;
      raw = await _get('${_issueUrl}archive/');
    }
    final issue = PlaneCompat.issue(raw);
    List comments = [];
    try {
      final data = await _get('${_issueUrl}comments/');
      comments = data is Map ? (data['results'] ?? []) : (data ?? []);
    } catch (e) {
      log('issue comments: $e');
    }
    return _IssueData(issue, comments);
  }

  Future<void> _addComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      const escape = HtmlEscape();
      await DioConfig().dioServe(
        hasAuth: true,
        url: '${_issueUrl}comments/',
        hasBody: true,
        httpMethod: HttpMethod.post,
        data: {
          'comment_html':
              text.split('\n').map((l) => '<p>${escape.convert(l)}</p>').join(),
          'access': 'INTERNAL',
        },
      );
      _comment.clear();
      setState(() => _future = _load());
    } catch (e) {
      if (mounted) {
        CustomToast.showToast(context,
            message: PlaneCompat.errorMessage(e), toastType: ToastType.failure);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _openInBrowser() {
    launchUrl(
      Uri.parse(Config.webPath(widget.isArchive
          ? '$workspaceSlug/projects/$projID/archives/issues/${widget.issueId}'
          : '$workspaceSlug/projects/$projID/issues/${widget.issueId}')),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(ProviderList.themeProvider).themeManager;
    return Scaffold(
      backgroundColor: theme.primaryBackgroundDefaultColor,
      appBar: CustomAppBar(
        text: widget.appBarTitle,
        onPressed: () => Navigator.pop(context),
        actions: [
          IconButton(
            tooltip: 'Open in browser',
            icon: Icon(Icons.open_in_new, color: theme.primaryTextColor),
            onPressed: _openInBrowser,
          ),
        ],
      ),
      body: FutureBuilder<_IssueData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
                child: CircularProgressIndicator(color: theme.primaryColour));
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CustomText(
                    'Could not load this work item: '
                    '${PlaneCompat.errorMessage(snapshot.error!)}',
                    type: FontStyle.Medium,
                    maxLines: 6,
                    color: theme.textErrorColor,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                      onPressed: () => setState(() => _future = _load()),
                      child: const Text('Retry')),
                ]),
              ),
            );
          }
          final data = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _future = _load());
              await _future;
            },
            child: _details(data, theme),
          );
        },
      ),
    );
  }

  Widget _details(_IssueData data, ThemeManager theme) {
    final issue = data.issue;
    final state = issue['state_detail'] as Map;
    String names(List items, String key) => items
        .map((e) => (e as Map)[key]?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .join(', ');
    final rows = <List<String>>[
      [
        'State',
        '${state['name'] ?? ''}'.isEmpty
            ? '${state['group']}'
            : '${state['name']}'
      ],
      ['Priority', '${issue['priority'] ?? 'none'}'],
      ['Assignees', names(issue['assignee_details'], 'display_name')],
      ['Labels', names(issue['label_details'], 'name')],
      ['Start date', '${issue['start_date'] ?? ''}'],
      ['Due date', '${issue['target_date'] ?? ''}'],
      ['Sub-issues', '${issue['sub_issues_count'] ?? 0}'],
    ];
    final description = '${issue['description_html'] ?? ''}';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CustomText(
          '${issue['project_detail']['identifier']}-${issue['sequence_id']}',
          type: FontStyle.Small,
          color: theme.tertiaryTextColor,
        ),
        const SizedBox(height: 6),
        CustomText(
          '${issue['name']}',
          type: FontStyle.H5,
          fontWeight: FontWeightt.Semibold,
          maxLines: 10,
          textAlign: TextAlign.left,
          color: theme.primaryTextColor,
        ),
        const SizedBox(height: 16),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 110,
                  child: CustomText(row[0],
                      type: FontStyle.Small, color: theme.tertiaryTextColor),
                ),
                Expanded(
                  child: CustomText(
                    row[1].isEmpty ? '-' : row[1],
                    type: FontStyle.Small,
                    maxLines: 4,
                    textAlign: TextAlign.left,
                    color: theme.primaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Divider(color: theme.borderSubtle01Color),
        CustomText('Description',
            type: FontStyle.Medium,
            fontWeight: FontWeightt.Medium,
            color: theme.primaryTextColor),
        _html(
            description.replaceAll(RegExp(r'<[^>]*>'), '').trim().isEmpty
                ? '<p>No description</p>'
                : description,
            theme),
        Divider(color: theme.borderSubtle01Color),
        CustomText('Comments (${data.comments.length})',
            type: FontStyle.Medium,
            fontWeight: FontWeightt.Medium,
            color: theme.primaryTextColor),
        for (final c in data.comments)
          if (c is Map)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: theme.borderSubtle01Color),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    '${(c['actor_detail'] is Map ? c['actor_detail']['display_name'] : null) ?? PlaneCompat.userById(c['actor'])['display_name']}'
                    ' · ${_date(c['created_at'])}',
                    type: FontStyle.XSmall,
                    color: theme.tertiaryTextColor,
                  ),
                  _html('${c['comment_html'] ?? ''}', theme),
                ],
              ),
            ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _comment,
                minLines: 1,
                maxLines: 5,
                style: theme.textFieldTextStyle,
                decoration: theme.textFieldDecoration
                    .copyWith(hintText: 'Add a comment'),
              ),
            ),
            IconButton(
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.send, color: theme.primaryColour),
              onPressed: _addComment,
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _html(String html, ThemeManager theme) => Html(
        data: html,
        style: {
          'body': Style(
            color: theme.primaryTextColor,
            margin: Margins.zero,
            padding: HtmlPaddings.only(top: 8),
          ),
        },
        onLinkTap: (url, _, __) {
          if (url != null) {
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
          }
        },
      );

  String _date(dynamic value) {
    final date = DateTime.tryParse('${value ?? ''}');
    return date == null
        ? ''
        : DateFormat('d MMM yyyy, HH:mm').format(date.toLocal());
  }
}

class _IssueData {
  _IssueData(this.issue, this.comments);
  final Map<String, dynamic> issue;
  final List comments;
}
