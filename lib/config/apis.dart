import 'package:plane/config/server_config.dart';

class APIs {
  /// [App based APIs]
  /// The server chosen by the user (see [ServerConfig]). Every URL below is
  /// a getter so it follows the server when the user changes it.
  static String get baseApi => ServerConfig.url ?? '';
  static set baseApi(String value) => ServerConfig.url = value;
  // Plane authentication is session (cookie) based and lives under /auth/.
  // The old JWT endpoints (/api/sign-in/, /api/magic-sign-in/, ...) were
  // removed from the Plane server and return 404 (makeplane/plane-mobile#171).
  // signIn / signUp / magicSignIn / magicSignUp are paths used with
  // SessionAuthService.login, which prepends [baseApi].
  static String get signUp => '/auth/sign-up/';
  static String get signIn => '/auth/sign-in/';
  static String get generateMagicLink => '$baseApi/auth/magic-generate/';
  static String get googleAuth => '$baseApi/api/social-auth/';
  static String get magicSignIn => '/auth/magic-sign-in/';
  static String get magicSignUp => '/auth/magic-sign-up/';
  static String get profile => '/api/users/me/';
  static String get listWorkspaceInvitaion =>
      '/api/users/me/invitations/workspaces/';
  static String get joinWorkspace => '$baseApi/api/users/me/invitations/workspaces/';
  static String get createWorkspace => '$baseApi/api/workspaces/';
  static String get inviteToWorkspace => '$baseApi/api/workspaces/\$SLUG/invite/';
  static String get inviteToProject =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/members/add/';
  static String get listWorkspaces => "$baseApi/api/users/me/workspaces/";
  static String get retrieveWorkspace => '$baseApi/api/workspaces/\$SLUG/';
  static String get getWorkspaceMembers => '$baseApi/api/workspaces/\$SLUG/members/';
  static String get workspaceSlugCheck =>
      '$baseApi/api/workspace-slug-check/?slug=SLUG';
  static String get fileUpload => '$baseApi/api/users/file-assets/';
  static String get listProjects => '$baseApi/api/workspaces/\$SLUG/projects/';
  static String get listModules =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/modules/';
  static String get listEstimates =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/estimates/';
  static String get favouriteModules =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/user-favorite-modules/';
  static String get createProjects => '$baseApi/api/workspaces/\$SLUG/projects/';
  // Full project list with is_favorite, member_role and members; the plain
  // /projects/ list only returns a few fields on current servers.
  static String get listProjectDetails =>
      '$baseApi/api/workspaces/\$SLUG/projects/details/';
  static String get favouriteProjects =>
      '$baseApi/api/workspaces/\$SLUG/user-favorite-projects/';
  static String get states =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/states/';
  static String get orderByGroupByTypeIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/?order_by=\$ORDERBY&group_by=\$GROUPBY&type=\$TYPE';
  static String get orderByGroupByTypeArchivedIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/archived-issues/?order_by=\$ORDERBY&group_by=\$GROUPBY&type=\$TYPE';
  static String get orderByGroupByIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/?order_by=\$ORDERBY&group_by=\$GROUPBY';
  static String get projectMembers =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/members/';
  static String get userIssueView =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/project-members/me';
  static String get myIssuesView =>
      '$baseApi/api/workspaces/\$SLUG/workspace-members/me/';
  static String get updateMyIssuesView =>
      '$baseApi/api/workspaces/\$SLUG/workspace-views/';
  static String get projectIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/';
  static String get moduleIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/modules/\$MODULEID/module-issues/';
  static String get moduleLinks =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/modules/\$MODULEID/module-links/';
  static String get cycleIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/cycles/\$CYCLEID/cycle-issues/';
  static String get transferIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/cycles/\$CYCLEID/transfer-issues/';
  static String get issueAttachments =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/\$ISSUEID/issue-attachments/';
  static String get issuelinks =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/\$ISSUEID/issue-links/';
  static String get issueLabels =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issue-labels/';
  static String get projectViews =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/project-views/';
  // Display properties moved from issue-properties/ to user-properties/.
  static String get issueProperties =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/user-properties/';
  static String get issueDetails =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/\$ISSUEID/';
  static String get subIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/issues/\$ISSUEID/sub-issues/';
  // Joining projects moved from projects/join/ (POST {project_ids}).
  static String get joinProject =>
      '$baseApi/api/users/me/workspaces/\$SLUG/projects/invitations/';
  static String get searchIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/search-issues/';
  static String get cycles =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/cycles/';
  static String get dateCheck =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/cycles/date-check/';
  static String get toggleFavoriteCycle =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/user-favorite-cycles/';
  static String get orderByGroupByCycleIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/cycles/\$CYCLEID/cycle-issues/?order_by=\$ORDERBY&group_by=\$GROUPBY&type=\$TYPE/';
  static String get orderByGroupByModuleIssues =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/modules/\$MODULEID/module-issues/?order_by=\$ORDERBY&group_by=\$GROUPBY&type=\$TYPE/';
  // my-issues/ was removed; workspace issues filtered by assignee/creator/
  // subscriber replace it. group_by is applied in the app (PlaneCompat).
  static String get myIssues =>
      '$baseApi/api/workspaces/\$SLUG/issues/?order_by=\$ORDERBY&group_by=\$GROUPBY&type=\$TYPE';
  static String get projectIdentifier =>
      "$baseApi/api/workspaces/\$SLUG/project-identifiers/?name=\$IDENTIFIER";
  static String get activity => '$baseApi/api/users/workspaces/\$SLUG/activities/';
  static String get isOnboarded => '$baseApi/api/users/me/onboard/';
  static String get dashboard =>
      "$baseApi/api/users/me/workspaces/\$SLUG/dashboard/";
  static String get integrations => "$baseApi/api/integrations/";
  static String get wokspaceIntegrations =>
      "$baseApi/api/workspaces/\$SLUG/workspace-integrations/";
  static String get sendForgotPassCode => "$baseApi/auth/forgot-password/";
  static String get resetPassword => "$baseApi/api/reset-password/\$UID/\$TOKEN/";
  static String get views =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/views/";
  static String get viewsFavourite =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/user-favorite-views/";
  static String get globalSearch => "$baseApi/api/workspaces/\$SLUG/search/";
  static String get listAllPages =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/?page_view=all";
  static String get listAllFavoritePages =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/?page_view=favorite";
  static String get listAllRecentPages =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/?page_view=recent";
  static String get getPages =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/";
  static String get pageBlock =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/\$PAGEID/page-blocks/";
  static String get createPage =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/";
  static String get favouritePage =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/user-favorite-pages/";
  static String get updatePageBlock =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/\$PAGEID/page-blocks/\$BLOCKID/";
  static String get deletePageBlock =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/\$PAGEID/page-blocks/\$BLOCKID/";
  static String get deletePage =>
      "$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/pages/\$PAGEID/";
  static String get notifications =>
      "$baseApi/api/workspaces/\$SLUG/users/notifications/";
  static String get retrieveWorkspaceIntegrations =>
      '$baseApi/api/workspaces/\$SLUG/workspace-integrations/';
  static String get retrieveGithubIntegrations =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/workspace-integrations/\$INTEGRATIONID/github-repository-sync/';
  static String get retrieveSlackIntegrations =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/workspace-integrations/\$INTEGRATIONID/project-slack-sync/';
  static String get memberProfile =>
      '$baseApi/api/workspaces/\$SLUG/user-profile/\$USERID/';
  static String get leaveWorkspace =>
      '$baseApi/api/workspaces/\$SLUG/members/leave/';
  static String get leaveProject =>
      '$baseApi/api/workspaces/\$SLUG/projects/\$PROJECTID/members/leave/';
  static String get releaseNotes => '$baseApi/api/release-notes/';
  static String get userStats =>
      '$baseApi/api/workspaces/\$SLUG/user-stats/\$USERID/';
  static String get userActivity =>
      '$baseApi/api/workspaces/\$SLUG/user-activity/\$USERID/?per_page=15';

  static String get userIssues =>
      '$baseApi/api/workspaces/\$SLUG/user-issues/\$USERID/';
  static String get pendingInvites => '$baseApi/api/workspaces/\$SLUG/invitations/';
  static String get retrieveUserRoleOnWorkspace =>
      '$baseApi/api/workspaces/\$SLUG/workspace-members/me/';
  static String get configApi => '$baseApi/api/instances/';
}
