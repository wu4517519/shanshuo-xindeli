%% ---------------------------------------
%% 全局事件监听接口
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(global_event_listener).
-export([
    app_start/1, loop_daily_zero_hour/2,
    loop_pm_per_hour/2,
    loop_five/2
]
).
-include("common.hrl").
-include("rank.hrl").

%% @doc 当服务器启动的时候调用
app_start(zone) -> %% 临时注释zhx
    ok;
app_start(_SrvType) ->
    ok.


%% @doc 每天0点调用
%% <div> 实际会是0点+几秒，这里只允许简单函数调用或发消息，不能有耗时操作，有的话请spawn一个进程处理</div>
loop_daily_zero_hour(zone, WeekNum) ->
    holiday_mgr:zero(),  %% 0点更新
%%    days_rank_mgr:zero_update(),
    arena_champion_mgr:zero_update(),
    arena_cluster_champion_mgr:zero_update(),
    replay_hall_mgr:zero_update(WeekNum),
%%    zs_war_mgr:zero_update(WeekNum),
    notify(0),
    ok;
loop_daily_zero_hour(center, _WeekNum) ->
    %% holiday_mgr:zero(),  %% 0点更新
    ok;
loop_daily_zero_hour(_SrvType, _WeekNum) -> ok.

%% @doc 每小时执行的定制器调用, 时间采用 PM （0~23）
%%loop_pm_per_hour(zone, 0) -> pass; %% 0点错开loop_daily_zero_hour/1 的处理，不执行
loop_pm_per_hour(zone, 6) ->
    notify(6);
loop_pm_per_hour(zone, 18) ->
    notify(18);
loop_pm_per_hour(_SrvType, _) -> pass.

loop_five(zone, _WeekNum) ->
    notify(5);
loop_five(center, 1) -> %% 0 , 1 表示跨服所在的组
    ok;
loop_five(_, _WeekNum) ->
    ok.

%% @doc 通知0、5点更新
notify(Clock) ->
    role_group:pack_send(world, 10994, {Clock}),
    ok.
