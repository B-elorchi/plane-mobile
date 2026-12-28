import 'package:plane/utils/plane_compat.dart';
import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plane/config/apis.dart';
import 'package:plane/provider/provider_list.dart';
import 'package:plane/services/dio_service.dart';
import 'package:plane/utils/enums.dart';

import '../repository/dashboard_service.dart';

class DashBoardProvider extends ChangeNotifier {
  DashBoardProvider(
      {required ChangeNotifierProviderRef<DashBoardProvider>? this.ref,
      required this.dashboardService});
  Ref? ref;
  DashboardService dashboardService;

  StateEnum getDashboardState = StateEnum.loading;
  StateEnum getIssuesClosedThisMonthState = StateEnum.loading;
  Map dashboardData = {};

  /// Why the dashboard could not be loaded, shown instead of zero counts.
  String? dashboardError;
  Map issuesClosedByMonth = {};
  int selectedMonthForissuesClosedByMonthWidget = DateTime.now().month;
  bool hideGithubBlock = false;

  Future getDashboard() async {
    getIssuesClosedByMonth(DateTime.now().month);
    getDashboardState = StateEnum.loading;
    try {
      final workspaceSlug = ref!
          .read(ProviderList.workspaceProvider)
          .selectedWorkspace
          .workspaceSlug;

      dashboardData = await dashboardService.getDashboardData(
          url: APIs.dashboard.replaceAll('\$SLUG', workspaceSlug));
      dashboardError = null;
      getDashboardState = StateEnum.success;
      notifyListeners();
    } catch (err) {
      log(err.toString());
      dashboardError = PlaneCompat.errorMessage(err);
      getDashboardState = StateEnum.error;
      notifyListeners();
    }
  }

  Future getIssuesClosedByMonth(int month) async {
    try {
      getIssuesClosedThisMonthState = StateEnum.loading;
      notifyListeners();
      final response = await DioConfig().dioServe(
        hasAuth: true,
        url: '${APIs.dashboard}?month=$month'.replaceAll(
            '\$SLUG',
            ref!
                .read(ProviderList.workspaceProvider)
                .selectedWorkspace
                .workspaceSlug),
        hasBody: false,
        httpMethod: HttpMethod.get,
      );
      issuesClosedByMonth = response.data;
      selectedMonthForissuesClosedByMonthWidget = month;
      getIssuesClosedThisMonthState = StateEnum.success;
      notifyListeners();
    } catch (e) {
      if (e is DioException) {
        log(e.response.toString());
      }
      log(e.toString());
      getIssuesClosedThisMonthState = StateEnum.error;
      notifyListeners();
    }
  }
}
