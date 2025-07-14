%%----------------------------------------------------
%% 周报管理进程
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(role_weekly_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_rank/2
    ,has_last_week_data/1
    ,get_last_week_data/1
    ,get_data/1
    ,get_type_alive_num/1
]).
-record(state, {}).
-include("common.hrl").
-include("weekly.hrl").
-include("role.hrl").
-include("rank.hrl").
-include("mail.hrl").
-include("partner.hrl").
-include("holiday.hrl").

%%%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),

    %% 角色周报数据
    d_ets_lib:new_d_ets(role_weekly_report, "dets/role_weekly_report.dets", #role_weekly_report.rid, set),
    d_ets_lib:load_dets_to_ets(role_weekly_report, undefined),

    %% 嘉年华数据 记录已发放分享奖励的玩家
    d_ets_lib:new_d_ets(role_carnival_share, "dets/role_carnival_share.dets", 1, set),
    d_ets_lib:load_dets_to_ets(role_carnival_share, undefined),

    Now = date:unixtime(),

    %% 设置周一04:00定时器，清除上上周数据
    NextTime = case sys_env:get(clear_weekly_data_time, 0) of
                   Time when is_integer(Time) andalso Time > 0 ->
                       Time;
                   _ ->
                       Time1 = Now + date:week_next_diff([1], {4, 0, 0}) + util:rand(0, 600),
                       sys_env:save(clear_weekly_data_time, Time1),
                       Time1
               end,
    util:set_timer(clear_data_timer, max(NextTime - Now, 1), clear_data),

    %% 设置周一08:00定时器，同步数据，周报结算，发送邮件
    NextTime1 = case sys_env:get(sync_weekly_report_time, 0) of
                   Time3 when is_integer(Time3) andalso Time3 > 0 ->
                       Time3;
                   _ ->
                       Time2 = Now + date:week_next_diff([1], {8, 0, 0}) + util:rand(0, 600),
                       sys_env:save(sync_weekly_report_time, Time2),
                       Time2
               end,
    util:set_timer(sync_weekly_report_timer, max(NextTime1 - Now, 1), sync_weekly_report),

    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    dets:insert(role_weekly_report, ets:tab2list(role_weekly_report)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;
%% 获取角色周报数据
do_handle_call({get_role_weekly, RoleId}, _From, State) ->
    Reply = role_weekly_lib:get_weekly_data(RoleId),
    {reply, Reply, State};
%% 领取周报分享奖励
do_handle_call({send_weekly_share_award, RoleId}, _From, State) ->
    Reply = role_weekly_lib:send_weekly_share_award(RoleId),
    {reply, Reply, State};
%% 领取嘉年华分享奖励
do_handle_call({send_carnival_share_award, RoleId}, _From, State) ->
    case holiday_lib:get_open_holiday([3043, 93043, 993043]) of
        #holiday{reward = [ShareAward, _]} ->
            case ets:lookup(role_carnival_share, RoleId) of
                [_ | _] ->
                    {reply, {false, ?LS("奖励已领取")}, State};
                _ ->
                    {MailAssets, MailItems} = format:split_assets_items(ShareAward),
                    Mail = {?T("【时光漂流】分享好礼"), ?T("亲爱的冒险者大人，这是您分享【时光漂流】活动获得的奖励，请查收！"), MailAssets, MailItems,  ?LS("【时光漂流】分享好礼")},
                    mail:send(RoleId, Mail),
                    Now = date:unixtime(),
                    ets:insert(role_carnival_share, {RoleId, Now}),
                    dets:insert(role_carnival_share, {RoleId, Now}),
                    {reply, ok, State}
            end;
        _ ->
            {reply, {false, ?LS("活动未开启")}, State}
    end;
do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info(clear_data, State) ->
    ?INFO("上上周周报数据清理:~w", [ets:info(role_weekly_report, size)]),
    Now = date:unixtime(),
    Fun = fun(Report = #role_weekly_report{end_time = EndTime}, Acc) ->
        case (Now - EndTime) > ?day_s(7) of
            true ->
                Acc;
            _ ->
                [Report | Acc]
        end
    end,
    NewList = ets:foldl(Fun, [], role_weekly_report),
    d_ets_lib:clear_d_ets(role_weekly_report),
    d_ets_lib:save_d_ets(role_weekly_report, NewList),
    ?INFO("上上周周报数据清理后:~w", [ets:info(role_weekly_report, size)]),
    NextTime = Now + date:week_next_diff([1], {4, 0, 0}) + util:rand(0, 600),
    sys_env:save(clear_weekly_data_time, NextTime),
    util:set_timer(clear_data_timer, max(NextTime - Now, 1), clear_data),
    {noreply, State};
do_handle_info(sync_weekly_report, State) ->
    ?INFO("开始计算周报标签，12:15:00推送周报邮件"),
    Now = date:unixtime(),
    Fun = fun(Report = #role_weekly_report{end_time = EndTime}, Acc) when (Now - EndTime) < ?day_s andalso (Now - EndTime) > 0 ->
            Taglist = role_weekly_lib:get_tag_list(Report, role_weekly_data:tag_list(), []),
            NReport = Report#role_weekly_report{tag_list = Taglist},
            [NReport | Acc];
        (_Report, Acc) ->
            Acc
    end,
    NewList = ets:foldl(Fun, [], role_weekly_report),
    d_ets_lib:save_d_ets(role_weekly_report, NewList),
    sys_env:save(alive_num_list, []),      %% 清除上周活跃数据
    
    %% 发送周报邮件(第一周先屏蔽，手动给指定玩家发)
    MailTime = date:now_diff(today, {12, 15, 0}),
    util:set_timer(send_global_mail, MailTime, {send_global_mail}),
    
    NextTime1 = Now + date:week_next_diff([1], {8, 0, 0}) + util:rand(0, 600),
    sys_env:save(sync_weekly_report_time, NextTime1),
    util:set_timer(sync_weekly_report_timer, max(NextTime1 - Now, 1), sync_weekly_report),
    {noreply, State};
%% 同步角色身上数据
do_handle_info({sync_role_data, RoleId, Partners, GetPartner, GetGold, GetRecruit, GetCrystal, SpriteList, SendPoint}, State) ->
    Data = #role_weekly_report{used_partners = OldPartners, get_partner = OldGetPartner, get_gold = OldGetGold, get_high_recruit = OldGetRecruit, get_crystal = OldGetCrystal, get_sprite = OldSpriteList, send_point = OldSendPoint} = get_data(RoleId),
    NewData = Data#role_weekly_report{used_partners = merge_partner_used(Partners, OldPartners), get_partner = OldGetPartner ++ GetPartner, get_gold = OldGetGold + GetGold, get_high_recruit = OldGetRecruit + GetRecruit, get_crystal = OldGetCrystal + GetCrystal, get_sprite = OldSpriteList ++ SpriteList, send_point = OldSendPoint + SendPoint},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 定时/下线同步角色基础数据
do_handle_info({time_sync_role_data, RoleId, Account, Name, Lev, FaceId, Power, RateRank, Channel, StarTowerRank, EndLessRank, PartnerInfos}, State) ->
    Data = get_data(RoleId),
    NewData = Data#role_weekly_report{account = Account, name = Name, lev = Lev, face_id = FaceId, power = Power, star_tower_rank = StarTowerRank, endless_rank = EndLessRank, drama_rate = RateRank, have_partners = PartnerInfos, channel = Channel},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 增加登录天数
do_handle_info({add_login_day, RoleId}, State) ->
    Data = #role_weekly_report{login_day = OldLoginDay} = get_data(RoleId),
    NewData = Data#role_weekly_report{login_day = OldLoginDay + 1},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 增加累计在线时长
do_handle_info({add_acc_time, RoleId, Time}, State) ->
    Data = #role_weekly_report{acc_time = OldAccTime} = get_data(RoleId),
    NewData = Data#role_weekly_report{acc_time = OldAccTime + Time},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 精英赛最高段位
do_handle_info({arena_elite_lev, RoleId, Lev}, State) ->
    Data = #role_weekly_report{arena_elite_lev = OldLev} = get_data(RoleId),
    NewData = Data#role_weekly_report{arena_elite_lev = max(OldLev, Lev)},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 跨服竞技场排名
do_handle_info({arena_cluster_rank, RoleId, Rank}, State) ->
    Data = #role_weekly_report{arena_cluster_rank = OldRank} = get_data(RoleId),
    NewData = Data#role_weekly_report{arena_cluster_rank = util:if_true(OldRank =:= 0, Rank, min(OldRank, Rank))},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 竞技场积分
do_handle_info({arena_score, RoleId, Score}, State) ->
    Data = #role_weekly_report{arena_score = OldScore} = get_data(RoleId),
    NewData = Data#role_weekly_report{arena_score = max(OldScore, Score)},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 跨服天梯排名
do_handle_info({sky_ladder_rank, RoleId, Rank}, State) ->
    Data = #role_weekly_report{sky_ladder_rank = OldRank} = get_data(RoleId),
    NewData = Data#role_weekly_report{sky_ladder_rank = util:if_true(OldRank =:= 0, Rank, min(OldRank, Rank))},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 周冠军赛排名
do_handle_info({cluster_champion_rank, RoleId, Rank}, State) ->
    Data = #role_weekly_report{cluster_champion_rank = OldRank} = get_data(RoleId),
    NewData = Data#role_weekly_report{cluster_champion_rank = util:if_true(OldRank =:= 0, Rank, min(OldRank, Rank))},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 组队竞技场排名
do_handle_info({arena_team_rank, RoleId, Rank}, State) ->
    Data = #role_weekly_report{arena_team_rank = OldRank} = get_data(RoleId),
    NewData = Data#role_weekly_report{arena_team_rank = util:if_true(OldRank =:= 0, Rank, min(OldRank, Rank))},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 元素圣殿排名
do_handle_info({element_rank, RoleId, Rank}, State) ->
    Data = #role_weekly_report{element_rank = OldRank} = get_data(RoleId),
    NewData = Data#role_weekly_report{element_rank = util:if_true(OldRank =:= 0, Rank, min(OldRank, Rank))},
    ets:insert(role_weekly_report, NewData),
    {noreply, State};
%% 发送全服邮件
do_handle_info({send_global_mail}, State) ->
%%    Now = date:unixtime(),
%%    {{Y, Month, Day}, {_, _, _}} = date:seconds_to_datetime(Now),
%%    EndTime = Now + date:week_next_diff([7], {23, 59, 59}),
%%    mail:global_send(#gmail{id = {role_weekly_report, {Y, Month, Day}}, end_time = EndTime, subject = ?T("冒险周报"),
%%        content = util:fbin(?T("亲爱的冒险者大人，您上周的冒险周报已生成，可<div fontsize=24 fontcolor=#289b14 href='weekly'> 点击查看最新周报</div>，分享周报还可获得100钻石哦"), []),
%%        conds = [{minlev, role_weekly_data:get_const(min_lev)}, {reg_time_end, Now - ?day_s(role_weekly_data:get_const(min_reg_day))},
%%            {logout_time_start, Now - ?day_s(role_weekly_data:get_const(max_logout_day))}, {platform_names_not, [<<"9377">>, <<"9377ios">>]}, {role_weekly_report, 1}]}),
%%
    {noreply, State};
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
do_handle_info(_Info, State) ->
    {noreply, State}.

%% 合并英雄使用次数
merge_partner_used([], Items) -> lists:reverse(lists:keysort(2, Items));
merge_partner_used([{Bid, Num} | T], Items) ->
    NewItems = case lists:keyfind(Bid, 1, Items) of
                   {_, Num1} -> lists:keyreplace(Bid, 1, Items, {Bid, Num + Num1});
                   _ -> [{Bid, Num} | Items]
               end,
    merge_partner_used(T, NewItems).

%% 获取当周数据，插入数据用
get_data(RoleId) ->
    Now = date:unixtime(),
    EndTime = case sys_env:get(weekly_this_week_time, 0) of
                  Time when is_integer(Time) andalso Time >= Now ->
                      Time;
                  Time when is_integer(Time) ->
                      sys_env:save(weekly_last_week_time, Time),    %% 本周第一次请求时将上周结束时间存入weekly_last_week_time
                      NewEndTime = Now + date:week_next_diff([7], {23, 59, 59}),
                      sys_env:save(weekly_this_week_time, NewEndTime),
                      NewEndTime;
                  _ ->
                      NewEndTime = Now + date:week_next_diff([7], {23, 59, 59}),
                      sys_env:save(weekly_this_week_time, NewEndTime),
                      NewEndTime
              end,
    case ets:lookup(role_weekly_report, {RoleId, EndTime}) of
        [Data = #role_weekly_report{}] ->
            Data;
        _ ->
            #role_weekly_report{rid = {RoleId, EndTime}, end_time = EndTime}
    end.

%% 判断是否有周报 获取上周数据，生成周报时用
has_last_week_data(RoleId) ->
    Now = date:unixtime(),
    EndTime = case sys_env:get(weekly_last_week_time, 0) of
                  Time when is_integer(Time) andalso Time < Now andalso Time > 0 ->
                      Time;
                  _ ->
                      NewEndTime = Now + date:week_next_diff([7], {23, 59, 59}) - ?day_s(7),    %% 容错，一般不会走到这里来
                      sys_env:save(weekly_last_week_time, NewEndTime),
                      NewEndTime
              end,
    ets:member(role_weekly_report, {RoleId, EndTime}).

%% 获取上周数据，生成周报时用
get_last_week_data(RoleId) ->
    Now = date:unixtime(),
    EndTime = case sys_env:get(weekly_last_week_time, 0) of
                  Time when is_integer(Time) andalso Time < Now andalso Time > 0 ->
                      Time;
                  _ ->
                      NewEndTime = Now + date:week_next_diff([7], {23, 59, 59}) - ?day_s(7),    %% 容错，一般不会走到这里来
                      sys_env:save(weekly_last_week_time, NewEndTime),
                      NewEndTime
              end,
    case ets:lookup(role_weekly_report, {RoleId, EndTime}) of
        [Data = #role_weekly_report{}] ->
            Data;
        _ ->
            {false, ?LS("找不到数据")}
    end.

%% 获取角色在榜上的排名
get_rank(RoleId, Type) ->
    List = rank:list(Type),
    case lists:keyfind(RoleId, #rank_rc.id, List) of
        #rank_rc{idx = Idx} ->
            Idx;
        _ ->
            0
    end.

%% @doc 获取本服满足条件的活跃人数
get_type_alive_num(Type) ->
    List = sys_env:get(alive_num_list, []),
    case list_util:keyfind(Type, List, 0) of
        Val when is_integer(Val) andalso Val > 0 ->
            max(role_weekly_data:get_const(limit_alive_num), Val);
        _ ->
            MinLev = get_lev(Type),
            AliveNum = max(get_alive_num(MinLev), 1),
            NewList = lists:keystore(Type, 1, List, {Type, AliveNum}),
            sys_env:save(alive_num_list, NewList),
            max(role_weekly_data:get_const(limit_alive_num), AliveNum)
    end.

get_lev(arena_elite_lev) ->
    MinLev = arena_elite_data:get_constant(open_person_lev_limit),
    MinLev;
get_lev(arena_cluster_rank) ->
    MinLev = arena_cluster_data:get_const(lev_limt),
    MinLev;
get_lev(star_tower_rank) ->
    MinLev = list_util:keyfind(lev, star_tower_data:get_constant(open_floor), 16),
    MinLev;
get_lev(arena_score) ->
    MinLev = arena_data:get_const(limit_lev),
    MinLev;
get_lev(endless_rank) ->
    MinLev = list_util:keyfind(lev, endless_data:get_const(open_lev), 25),
    MinLev;
get_lev(sky_ladder_rank) ->
    MinLev = sky_ladder_data:get_const(join_min_lev),
    MinLev;
get_lev(cluster_champion_rank) ->
    MinLev = sky_ladder_data:get_const(join_min_lev),      %% 周冠军赛开启条件为跨服天梯前256名
    MinLev;
get_lev(arena_team_rank) ->
    MinLev = arena_team_data:get_const(open_lev),
    MinLev;
get_lev(element_rank) ->
    MinLev = element_temple_data:get_const(join_lev),
    MinLev;
get_lev(drama_rate) ->
    MinLev = 0,     %% 剧情副本无开启限制
    MinLev;
get_lev(_) ->
    0.

%% @doc 获取本服满足条件的活跃人数
get_alive_num(Lev) ->
    LimitDay = role_weekly_data:get_const(active_logout_day),
    LimitTime = date:unixtime() - ?day_s(LimitDay),
    case db:get_one("select count(*) from role where lev >= ? and (logout_time >= ? or login_time >= ?)", [Lev, LimitTime, LimitTime], 60000) of
        {ok, Num} -> Num;
        _ -> 0
    end.


