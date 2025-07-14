%%----------------------------------------------------
% 活动管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_mgr).
-behaviour(gen_server).
-export([
    get_holiday_sec/0
    ,get_holiday_hour/0
    ,get_holiday_real_open_time/1
    ,set_holiday_hour/1
    ,reload/0
    ,check_start/0
    ,notify/1
    ,get_holiday_total_end_ms/1  %% 获取总活动的结束时间
    ,zero/0
    ,apply/1
    ,check_expire/0
    ,holiday_accumulate_set/0
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([merge_do_rank_award/1]).
-export([merge_do_calc_holiday/1]).
-export([has_holiday/0]).
-record(holiday_state, {
    db_total = undefined       %% 当前的总活动
    , data_total = []    %% 开服活动的总活动
}
).
-include("common.hrl").
-include("holiday.hrl").
-include("activity.hrl").
-include("condition.hrl").
-include("rank.hrl").

%% @doc 查询结果
-spec has_holiday() -> ok.
has_holiday() ->
    P = sys_env:get(platform),
    Z = sys_env:get(zone_id),
    case holiday_lib:get_open_holiday([?hd_7009_rank_secret_dun, ?hd_97009_rank_secret_dun, ?hd_997009_rank_secret_dun]) of
        #holiday{camp_id = CampId} ->
            ?P("平台:~ts   区号:~w 活动id:~w", [P, Z, CampId]);
        _ ->
            ok
    end.

%% @doc 合服前统计开启中的活动
-spec merge_do_calc_holiday(map()) -> ok.
merge_do_calc_holiday(_Args) ->
    AllHolidays1 = ets:tab2list(?ets_holiday),
    Fun = fun(Holiday = #holiday{camp_id = CampId}, {AllT, ExpireT}) ->
            case is_merge_open(Holiday) of
                true -> {[CampId | AllT], ExpireT};
                _ -> {AllT, [CampId | ExpireT]}
            end
        end,
    {AllHolidays, ExpireHolidays} = lists:foldl(Fun, {[], []}, AllHolidays1),
    SrvIds = sys_lib:srv_full_id(),
    SrvHolidays = [{SrvId, AllHolidays, ExpireHolidays} || SrvId <- SrvIds],
    dets:insert(holiday_merge_holiday, SrvHolidays).

is_merge_open(#holiday{tbid = Tbid, end_time = EndTime}) when (Tbid >= 7000 andalso Tbid =< 7005) orelse Tbid =:= 7009 ->  %% 这时是展示期，活动已过期
    Now = date:unixtime(),
    EndTime - ?day_s > Now;
is_merge_open(Holiday) ->
    holiday_lib:is_open(Holiday).

%% @doc 合服前处理排行活动结算
-spec merge_do_rank_award(map()) -> ok.
merge_do_rank_award(_Args) ->
    AllHolidays1 = ets:tab2list(?ets_holiday),
    AllHolidays = [Holiday || Holiday = #holiday{} <- AllHolidays1, holiday_lib:is_open(Holiday)],
    RankHolidays = [H || H = #holiday{tbid = Tbid} <- AllHolidays, (Tbid >= 7000 andalso Tbid =< 7005) orelse Tbid =:= 7009],  %% 暂时只处理7001~7005
    do_merge_do_rank_award(RankHolidays).
do_merge_do_rank_award([]) -> ok;
do_merge_do_rank_award([Holiday | Others]) ->
    holiday_rule_rank:merge_apply_reward(Holiday),
    do_merge_do_rank_award(Others).

%% @doc 热更前调用  在玩家登录前调用  保存活动积天豪礼信息
holiday_accumulate_set() ->
    case holiday_lib:get_open_holiday([?hd_1021_accumulate_day, ?hd_91021_accumulate_day, ?hd_991021_accumulate_day]) of
        #holiday{camp_id = CampId, bid = Bid, reward = Award} ->
            OPenSrvDay = date:open_srv_day() - 1,
            Period = OPenSrvDay div 15 + 1,
            sys_env:save(holiday_accumulate_info, {CampId, Bid, Period, Award, OPenSrvDay}),
            ?DEBUG("积天豪礼:~w", [sys_env:get(holiday_accumulate_info)]),
            ok;
        _ ->
            ?ERR("严重问题:积天豪礼执行脚本时没有旧数据", []),
            {false, ?T("严重问题:积天豪礼执行脚本时没有旧数据")}
    end.

%% @doc 获取活动真实开启时间
-spec get_holiday_real_open_time(pos_integer()) -> non_neg_integer() | false.
get_holiday_real_open_time(CampId) ->
    case ets:lookup(holiday_real_open_time, CampId) of
        [{CampId, OpenTime}|_] -> OpenTime;
        _ -> false
    end.

%% @doc 获取活动偏移时间(秒)
-spec get_holiday_sec() -> non_neg_integer().
get_holiday_sec() ->
    ?hour_s(get_holiday_hour()).

%% @doc 获取活动偏移天数(活动的开启时间 = 自然时间-活动天数)  主要是活动测试用的
-spec get_holiday_hour() -> non_neg_integer().
get_holiday_hour() ->
    sys_env:get('holiday_hour', 0).

%% @doc 设置活动偏移天数
-spec set_holiday_hour(non_neg_integer()) -> ok.
set_holiday_hour(Hour) when is_integer(Hour) ->
    sys_env:set('holiday_hour', Hour).

%% @doc 获取总活动的结束时间
-spec get_holiday_total_end_ms(pos_integer()) -> pos_integer().
get_holiday_total_end_ms(?holiday_type_role) ->
    case get(?holiday_role_cache) of
        [#holiday_total{end_time = EndTime} | _] -> EndTime;
        _ -> date:unixtime() + ?day_s(30)
    end;
get_holiday_total_end_ms(Type) ->
    case call({get_total_end_time, Type}) of
        {ok, EndTime} -> EndTime;
        _ -> date:unixtime() + ?day_s(15)
    end.

%% @doc 通知活动0、5点更新
notify(Clock) ->
    role_group:pack_send(world, 16607, {Clock}),
    ok.

%% @doc 检查活动状态
-spec check_start() -> ok.
check_start() ->
    ?MODULE ! {check, next_load},
    ?MODULE ! {check_ico, db_total}, %% 运营活动显示在精彩活动中
    ?MODULE ! {check_ico, data_total, 104, ?activity_holiday_mergesrv},
    ?MODULE ! {check_ico, [?hd_3001_func_boss, ?hd_93001_func_boss, ?hd_993001_func_boss]},
    ?MODULE ! {check_ico, [?hd_3006_func_partner, ?hd_93006_func_partner, ?hd_993006_func_partner]},
    ?MODULE ! {check_ico, [?hd_1009_charge_back, ?hd_91009_charge_back, ?hd_991009_charge_back]},
    ?MODULE ! {check_ico, [?hd_1011_charge_login], ?activity_holiday_merge_login},
%%    ?MODULE ! {check_ico, [?hd_1029_charge_gift, ?hd_91029_charge_gift, ?hd_991029_charge_gift], ?activity_1029_charge_gift},
    holiday_groupon:check_status(),
    holiday_dial_mgr:check(),
%%    holiday_snatch_lib:fire(),
    holiday_term_begins_mgr:check_status(),
    holiday_petard_mgr ! {check},
    holiday_merge_goal_mgr:info(check_status),
    holiday_valentines_mgr:info(check_status),
    monopoly_dungeons:reload(),
    holiday_nian_mgr:reload(),
    holiday_practise_tower_mgr:info(check_status),
    %% ?MODULE ! {check_ico, [?hd_91014_charge_sale_star], 1004},
    ok.

%% @doc 执行方法
-spec apply(tuple()) -> ok.
apply(Mfa) ->
    info({apply, Mfa}).

%% @doc 活动生载
-spec reload() -> ok.
reload() -> ?MODULE ! reload.

%% @doc 零点更新
zero() -> ?MODULE ! zero.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

%% @doc 启动活动管理进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    d_ets_lib:new_d_ets(holiday_data, "dets/holiday_data.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_data, undefined),
    ets:new(?ets_holiday, [set, named_table, public, {keypos, #holiday.bid}]),
    ExpireTab = ?holiday_expire_tab,
    {ok, ExpireTab} = dets:open_file(ExpireTab, [{file, ?holiday_expire_tab_path}, {keypos, 1}]),
    ExpireTab = ets:new(ExpireTab, [set, named_table, public, {keypos, 1}]),
    init_expire(),

    d_ets_lib:new_d_ets(holiday_real_open_time, "dets/holiday_real_open_time.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_real_open_time, undefined),

    %% 统计合服前开启中的活动(用于合服后补偿)
    d_ets_lib:new_d_ets(holiday_merge_holiday, "dets/holiday_merge_holiday.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_merge_holiday, undefined),

    State =
    case game_lib:is_ios_verify() of
        true -> #holiday_state{};
        _ -> load(#holiday_state{})
    end,
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call({get_total_end_time, ?holiday_type_normal}, _From, State = #holiday_state{db_total = #holiday_total{end_time = EndTime}}) ->
    {reply, {ok, EndTime}, State};
handle_call({get_total_end_time, ?holiday_type_opensrv}, _From, State = #holiday_state{data_total = L}) ->
    case lists:keyfind(103, #holiday_total.id, L) of 
        #holiday_total{end_time = EndTime} ->
            {reply, {ok, EndTime}, State};
        _ ->
            {reply, {ok, 0}, State}
    end;
handle_call({get_total_end_time, ?holiday_type_mergesrv}, _From, State = #holiday_state{data_total = L}) ->
    case lists:keyfind(104, #holiday_total.id, L) of 
        #holiday_total{end_time = EndTime} ->
            {reply, {ok, EndTime}, State};
        _ ->
            {reply, {ok, 0}, State}
    end;
handle_call({get_total_end_time, _Type}, _From, State) ->
    {reply, {ok, 0}, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 0点更新
handle_info(zero, State) ->
    ?INFO("活动0点更新"),
    NewState = load(State),
    holiday_groupon:exchange_clean_buy(day),
    holiday_lucky_dog_mgr:info(zero),
    case cluster_lib:is_normal_srv() of
        true ->
            holiday_role:zero_flush(all),
            notify(0),
            ok;
        _ -> ok
    end,
    {noreply, NewState};

%% 重新加载活动
handle_info(reload, State) ->
    ?INFO("活动重新加载"),
    NewState = load(State),
    case cluster_lib:is_normal_srv() of
        true ->
            holiday_role:reload(all),
            notify(0),
            ok;
        _ -> ok
    end,
    {noreply, NewState};

%% 下次活动自动重载
handle_info({check, next_load}, State = #holiday_state{db_total = #holiday_total{end_time = EndTime}}) ->
    Now = date:unixtime(),
    AfterSec = max(0, EndTime - Now),
    case Now < EndTime andalso AfterSec < ?day_s(3) of
        true ->
            ?INFO("~w秒后，检测节日活动", [AfterSec]),
            util:set_timer({check, next_reload}, AfterSec + 10, reload);
        false ->
            ignore
    end,
    {noreply, State};

%% 总活动图标（运营活动）
handle_info({check_ico, db_total}, State = #holiday_state{db_total = HolidayTotal}) ->
    ActHolidayAll = ?activity_holiday_all,
    case HolidayTotal of
        #holiday_total{start_time = StartTime, end_time = EndTime, is_show = IsShow, open_day = OpenDay, id = Id, name = Name, icon_id = IconId} when ActHolidayAll > 0 ->
            CurOpenDay = game_lib:server_open_time(day),
            case CurOpenDay > OpenDay of%% 开服天数不够,不开活动
                true ->
                    Now = date:unixtime(),
                    if
                        IsShow =/= 1 ->
                            activity_global:set_activity(ActHolidayAll, ?activity_status_end, [0]);
                        Now >= EndTime ->
                            holiday_rule_rank:clear_rank(db),
                            activity_global:set_activity(ActHolidayAll, ?activity_status_end, [0]);
                        Now < StartTime ->          %% 活动未开始
                            %% 设置闹钟检测开始
                            AfterSec = min(StartTime - Now, ?day_s(20)),
                            util:set_timer({check_ico, db_total}, AfterSec + 1, {check_ico, db_total}),
                            ?INFO("总活动[~w:~w:~ts]距离开始时间:~w", [Id, IconId, Name, AfterSec]),
                            activity_global:set_activity(ActHolidayAll, ?activity_status_end, [0]);
                        true ->                     %% 活动正在进行
                            %% 设置闹钟检测结束
                            AfterSec = min(EndTime - Now, ?day_s(20)),
                            ?INFO("总活动[~w:~w:~ts]距离结束时间:~w", [Id, IconId, Name, AfterSec]),
                            util:set_timer({check_ico, db_total}, AfterSec + 1, {check_ico, db_total}),
                            activity_global:set_activity(ActHolidayAll, ?activity_status_start, [EndTime,IconId])
                    end;
                false ->
                    activity_global:set_activity(ActHolidayAll, ?activity_status_end, [0])
            end;
        _ ->
            activity_global:set_activity(ActHolidayAll, ?activity_status_end, [0])
    end,
    activity_global:broadcast_activity(ActHolidayAll, world),
    {noreply, State};


%% 开服活动总活动图标
handle_info({check_ico, data_total, Id, Icon}, State = #holiday_state{data_total = L}) ->
    %% 开服活动出现在精彩活动中，合服活动是独立图标
    case lists:keyfind(Id, #holiday_total.id, L) of
        #holiday_total{start_time = StartTime, name = Name, end_time = EndTime, is_show = 1, type = Type} ->
            Now = date:unixtime(),
            if
                Now >= EndTime ->           %% 活动结束了
                    holiday_rule_rank:clear_rank(data),
                    activity_global:set_activity(Icon, ?activity_status_end, [0]);
                Now < StartTime ->          %% 活动未开始
                    %% 设置闹钟检测开始
                    AfterSec = min(StartTime - Now, ?day_s(20)),
                    util:set_timer({check_ico, data_total, Icon}, AfterSec + 1, {check_ico, data_total, Id, Icon}),
                    ?INFO("活动[~w:~ts]图标[~w:~w]距离开始时间:~w", [Id, Name, Icon, Type, AfterSec]),
                    activity_global:set_activity(Icon, ?activity_status_end, [0]);
                true ->                     %% 活动正在进行
                    %% 设置闹钟检测结束
                    AfterSec = min(EndTime - Now, ?day_s(20)),
                    util:set_timer({check_ico, data_total, Icon}, AfterSec + 1, {check_ico, data_total, Id, Icon}),
                    ?INFO("活动[~w:~ts]图标[~w:~w]距离结束时间:~w", [Id, Name, Icon, Type, AfterSec]),
                    case Type of
                        ?holiday_type_opensrv -> %% 开始的图标
                            activity_global:set_activity(Icon, ?activity_status_end, [0]);
                        ?holiday_type_mergesrv -> %% 开始的图标
                            activity_global:set_activity(?activity_holiday_opensrv, ?activity_status_end, [0]),
                            case holiday_lib:list_type_holiday(Type) of
                                [] ->
                                    activity_global:set_activity(Icon, ?activity_status_end, [0]);
                                _ ->
                                    activity_global:set_activity(Icon, ?activity_status_start, []) % 应客户端要求，不发送EndTime
                            end;
                        _ -> ignore
                    end
            end;
        _ ->
            activity_global:set_activity(Icon, ?activity_status_end, [0])
    end,
    activity_global:broadcast_activity(Icon, world),
    {noreply, State};

%% 独立活动图标
handle_info({check_ico, Bids = [Bid | _]}, State) ->
    AGId = holiday_ico:get_ico(Bid),
    self() ! {check_ico, Bids, AGId},
    {noreply, State};
handle_info({check_ico, Bids = [Bid | _], AGId}, State) when AGId > 0 ->
    {IsNeedClose, NewAGId} =
    case holiday_lib:get_holiday(Bids) of
        #holiday{camp_id = CampId, start_time = StartTime, end_time = EndTime} ->
            Now = date:unixtime(),
            MainIco = holiday_lib:get_main_ico(CampId),
            NAGid = util:if_true(MainIco =:= 0, AGId, MainIco),
            if
                Now >= EndTime ->           %% 活动结束了
                    {true, NAGid};
                Now < StartTime ->          %% 活动未开始
                    %% 设置闹钟检测开始
                    AfterSec = min(StartTime - Now, ?day_s(20)),
                    util:set_timer({check_ico, Bid}, AfterSec + 1, {check_ico, Bids}),
                    ?INFO("活动[~w]距离开始时间:~w", [Bid, AfterSec]),
                    %% 未开始，先把图标关闭
                    {true, NAGid};
                true ->                     %% 活动正在进行
                    %% 设置闹钟检测结束
                    AfterSec = min(EndTime - Now, ?day_s(20)),
                    util:set_timer({check_ico, Bid}, AfterSec + 1, {check_ico, Bids}),
                    ?INFO("活动[~w]距离结束时间:~w", [Bid, AfterSec]),
                    activity_global:set_and_push(NAGid, ?activity_status_start, [EndTime], Bid),
                    {false, NAGid}
            end;
        _ ->
            {true, AGId}
    end,
    case IsNeedClose of
        false -> ignore;
        true ->
            activity_global:set_and_push(NewAGId, ?activity_status_end, [0], Bid)
    end,
    {noreply, State};

%% 执行方法
handle_info({apply, Mfa}, State) ->
    try 
        case Mfa of 
            {F} -> erlang:apply(F);
            {F, A} -> erlang:apply(F, A);
            {M, F, A} -> erlang:apply(M, F, A)
        end 
    catch 
        X:Y ->
            ?ERR("执行方法时出错:~w x:~w,~w ~w", [Mfa, X, Y, erlang:get_stacktrace()]) 
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    d_ets_lib:save(holiday_data),
    util:close_dets(?holiday_expire_tab),
    ?INFO("活动关闭"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%---------------------------------------
%% 内部方法
%%---------------------------------------

%% @doc 加载活动
load(State) ->
    Now = date:unixtime(),
    put(open_day, max(1, game_lib:server_open_time(day) - get_holiday_hour() div 24)),
    put(platform, list_to_atom(sys_env:get(platform))),
    put(srv_id, sys_env:get(server_id)),
    State1 = State#holiday_state{db_total = undefined, data_total = []},
    OldList = ets:tab2list(?ets_holiday),
    {State2, DbSonList} = load_db(State1, Now),
    {State3, DataSonList} = load_data(State2, Now),
    AllSonList = DbSonList ++ DataSonList,
    [ets:delete(?ets_holiday, Bid) || #holiday{bid = Bid} <- OldList, (not lists:keymember(Bid, #holiday.bid, AllSonList))], %% 删除掉之前的旧活动
    son_to_ets(list_util:keyresort(#holiday.end_time, AllSonList), AllSonList, Now),
    dump_expire(),
    check_start(),
    State3.

%% 从数据表加载总活动
load_data(State, Now) ->
    State2 = load_data_total(holiday_role_data:list_open_total(), State, Now),
    SonList1 = load_data_son(State2#holiday_state.data_total, Now, []),
    SonL = holiday_role_data:list_open_son(0),
    SonList = do_load_data_son(SonL, #holiday_total{}, Now, SonList1),
    {State2, SonList}.

%% 从数据表加载子活动
load_data_son([], _Now, L) ->
    L;
load_data_son([Total = #holiday_total{id = Id} | T], Now, L) ->
    NewL = do_load_data_son(holiday_role_data:list_open_son(Id), Total, Now, L),
    load_data_son(T, Now, NewL).
do_load_data_son([], _Total, _Now, L) ->
    L;
do_load_data_son([CampId | T], Total, Now, L) ->
    Holiday = #holiday{bid = Bid, start_time = ST, end_time = ET, total_id = TotalId, title = Title, platform_id = WhilePlatform, platform_exclude_id = BlackPlatform, hide_srv_ids = HideSrvIds} = holiday_role_data:get_open(CampId),
    Platform = get(platform),
    SrvId = get(srv_id),
    NewL =
    case WhilePlatform =:= [] orelse lists:member(Platform, WhilePlatform) of
        true ->
            case lists:member(Platform, BlackPlatform) orelse lists:member(SrvId, HideSrvIds) of
                true ->
                    L;
                _ ->
                    HolidaySec = get_holiday_sec(),
                    StartTime = date:parse_time(ST) - HolidaySec,
                    EndTime = date:parse_time(ET) - HolidaySec,
                    case StartTime =< Now andalso EndTime > Now of
                        true ->
                            case check_open(Holiday#holiday{start_time = StartTime, end_time = EndTime, tbid = holiday_lib:get_tbid(Bid)}) of 
                                {ok, NewHoliday = #holiday{start_time = NewStartTime, end_time = NewEndTime}} ->
                                    ?INFO("加载活动[~w/~w:~ts]成功:~w=>~w", [TotalId, CampId, Title, date:seconds_to_datetime(NewStartTime), date:seconds_to_datetime(NewEndTime)]),
                                    [NewHoliday | L];
                                _ ->
                                    L 
                            end;
                        _ ->
                            L
                    end
            end;
        _ ->
            L
    end,
    do_load_data_son(T, Total, Now, NewL).

%% 加载数据表总活动
load_data_total([], State, _Now) ->
    State;
load_data_total([Total = #holiday_total{id = Id, name = Name, start_time = ST, end_time = ET, status = ?true} | T], State = #holiday_state{data_total = L}, Now) ->
    HolidaySec = get_holiday_sec(),
    StartTime = date:parse_time(ST) - HolidaySec,
    EndTime = date:parse_time(ET) - HolidaySec,
    case StartTime =< Now andalso (EndTime =:= 0 orelse EndTime > Now) of
        true ->
            ?INFO("加载数据表到总活动[~w:~ts] 时间:~w=>~w", [Id, Name, date:seconds_to_datetime(StartTime), date:seconds_to_datetime(EndTime)]),
            NewTotal = Total#holiday_total{start_time = StartTime, end_time = EndTime},
            load_data_total(T, State#holiday_state{data_total = [NewTotal | L]}, Now);
        _ ->
            load_data_total(T, State, Now)
    end;
load_data_total([_ | T], State, Now) ->
    load_data_total(T, State, Now).

%% 从数据库加载
load_db(State, Now) ->
    State2 = load_db_total(State, Now),
    SonList = load_db_son(State2, Now),
    {State2, SonList}.

%% 加载后台总活动
load_db_total(State, Now) ->
    CurOpenDay = get(open_day),
    case db:get_row(get_sql(total), [Now, CurOpenDay]) of
        {ok, [Id, Name, IconId, StartTime, EndTime, OpenDay, MergeDay, IsShow]} ->
            ?INFO("加载到总活动[~w:~w:~ts] 时间:~w=>~w", [Id, IconId, Name, date:seconds_to_datetime(StartTime), date:seconds_to_datetime(EndTime)]),
            HolidayTotal = #holiday_total{
                id = Id
                , name = Name
                , icon_id = IconId
                , start_time = StartTime
                , end_time = EndTime
                , status = 1
                , open_day = OpenDay
                , merge_day = MergeDay
                , is_show = IsShow
            },
            State#holiday_state{db_total = HolidayTotal};
        _ ->
            State
    end.

%% 加载后台子活动
load_db_son(#holiday_state{db_total = #holiday_total{id = Id} = Total}, _Now) ->
    case db:get_all(get_sql(son), [Id]) of
        {error, undefined} -> [];
        {error, _Why} -> [];
        {ok, Data} ->
            do_load_db_son(Total, Data, [])
    end;
load_db_son(_, _Now) -> [].

do_load_db_son(_Total, [], R) -> R;
do_load_db_son(Total = #holiday_total{open_day = OpenDay, merge_day = MergeDay}, [[Bid, TotalId, CampId, StartTime, EndTime,
    Title, Title2, Ico, TypeIco, TopBanner, RuleStr, TimeStr, BottomAlert, SortVal,
    RewardTitle, Reward, CliReward, ItemEffect, MailSubject, MailContent, PanelType,
    StartOpenDay, PShowReward, OpenDayMin, OpenDayMax] | L], R
) ->
    HolidaySec = get_holiday_sec(),
    CurOpenDay = get(open_day),
    R2 = case check_son_open(CurOpenDay, StartTime - HolidaySec, date:unixtime(zero), StartOpenDay, OpenDayMin, OpenDayMax) of
        true ->
            Holiday = #holiday{
                         bid = Bid
                         , tbid = holiday_lib:get_tbid(Bid)
                         , total_id = TotalId
                         , camp_id = CampId
                         , start_time = StartTime - HolidaySec
                         , end_time = EndTime - HolidaySec
                         , title = Title
                         , title2 = Title2
                         , ico = Ico
                         , type_ico = TypeIco
                         , top_banner = TopBanner
                         , rule_str = RuleStr
                         , time_str = TimeStr
                         , bottom_alert = BottomAlert
                         , sort_val = SortVal
                         , reward_title = RewardTitle
                         , reward = util:binary_to_term(Reward)
                         , cli_reward = CliReward
                         , item_effect = util:binary_to_term(ItemEffect)
                         , open_day = OpenDay           % 开服多少天后起作用
                         , merge_day = MergeDay          % 合服多少天后起作用
                         , open_day_min = OpenDayMin
                         , open_day_max = OpenDayMax
                         , mail_subject = (MailSubject)
                         , mail_content = (MailContent)
                         , panel_type = PanelType
                         , process_show_reward = PShowReward
                        },
            case is_list(Holiday#holiday.reward) of%% 如果奖励不是列表的话,不加载活动
                true ->
                    ?INFO("加载活动[~w/~w:~ts]成功:~w=>~w", [TotalId, CampId, Title, date:seconds_to_datetime(Holiday#holiday.start_time), date:seconds_to_datetime(Holiday#holiday.end_time)]),
                    [Holiday | R];
                false ->
                    ?ERR("活动奖励配置有问题!bid ~w ~ts, Holiday ~w", [Bid, Title, Holiday#holiday.reward]),
                    R
            end;
        _ ->
            R
    end,
    do_load_db_son(Total, L, R2).

check_son_open(CurOpenDay, _StartTime, _Today, StartOpenDay, _OpenDayMin, _OpenDayMax) when CurOpenDay < StartOpenDay->
    false;
check_son_open(_CurOpenDay, _StartTime, _Today, _StartOpenDay, 0, 0)->
    true;
check_son_open(CurOpenDay, _StartTime, _Today, _StartOpenDay, OpenDayMin, OpenDayMax)->
    CurOpenDay >= OpenDayMin andalso (OpenDayMax =:= 0 orelse CurOpenDay =< OpenDayMax).

get_sql(total) ->
    "SELECT `id`,`name`,`icon_id`,`start_time`,`end_time`,"
    "`open_day`,`merge_day`,`is_show` FROM `mod_holiday_total`"
    " WHERE `status`=1 AND end_time>=? and open_day <= ?"
    " order by end_time limit 1";
get_sql(son) ->
    "SELECT `bid`,`total_id`,`camp_id`,`start_time`,`end_time`,"
    "`title`,`title2`,`ico`,`type_ico`,`top_banner`,`rule_str`,"
    "`time_str`,`bottom_alert`,`sort_val`,"
    "`reward_title`,`reward`, `cli_reward`, `item_effect`, `mail_subject`,`mail_content`,"
    "`panel_type`,`start_open_day`,`process_show_reward`,`open_day_min`,`open_day_max` FROM `mod_holiday_son` WHERE total_id=? and status = 1".

%% 子活动更新到ets
son_to_ets([], _AllSonList, _Now) -> ok;
son_to_ets([Holiday = #holiday{bid = Bid, start_time = StartTime, end_time = EndTime} | L], AllSonList, Now) ->
    case holiday_lib:get_holiday(Bid) of
        undefined ->
            ets:insert(?ets_holiday, Holiday);
        Holiday -> pass; %% 活动没变化
        OldH = #holiday{start_time = ST1} ->
            case (EndTime > Now andalso StartTime < ST1) orelse not lists:member(OldH, AllSonList) of%% 如果新活动是在活动期间,并且开始时间比老的早的话,替换
                true ->
                    ets:insert(?ets_holiday, Holiday);
                _ -> ignore
            end
    end,
    init_holiday_son(Holiday),
    son_to_ets(L, AllSonList, Now).

%% 活动初始化
init_holiday_son(Holiday = #holiday{tbid = Bid}) when Bid >= 7000 andalso Bid =< 7999 ->
    holiday_rule_rank:init(Holiday);
init_holiday_son(Holiday = #holiday{tbid = Bid}) when Bid >= 3000 andalso Bid =< 3999 ->
    holiday_rule_func:set_timer(Holiday);
init_holiday_son(_) -> ok.

%% @doc 初始化过期活动
init_expire() ->
    Tab = ?holiday_expire_tab,
    Prolong = ?day_s(2),
    Fun = fun(H = {CampId, Data}, {Time, Add, Del}) ->
                  case maps:get(end_time, Data, undefined) of
                      EndTime when is_integer(EndTime) andalso EndTime + Prolong > Time ->
                          {Time, [H | Add], Del};
                      _ ->
                          {Time, Add, [CampId | Del]}
                  end
          end,
    {_, AddL, DelL} = dets:foldl(Fun, {date:unixtime(), [], []}, Tab),
    [dets:delete(Tab, CampId) || CampId <- DelL],
    ets:insert(Tab, AddL),
    expire_timer(),
    ok.

%% @doc 检查超时活动数据
check_expire() ->
    Tab = ?holiday_expire_tab,
    Prolong = ?day_s(2),
    Fun = fun({CampId, Data}, {Time, Del}) ->
                  case maps:get(end_time, Data, undefined) of
                      EndTime when is_integer(EndTime) andalso EndTime + Prolong > Time ->
                          {Time, Del};
                      _ ->
                          {Time, [CampId | Del]}
                  end;
             (Unknow, Rtn) ->
                  ?ERR("未知的过期活动数据Unknow:~w, Rtn:~w", [Unknow, Rtn]),
                  Rtn
          end,
    {_, DelL} = ets:foldl(Fun, {date:unixtime(), []}, Tab),
    [ets:delete(Tab, CampId) || CampId <- DelL],
    [dets:delete(Tab, CampId) || CampId <- DelL],
    expire_timer(),
    ok.

%% @doc 设置检查超时数据定时器
expire_timer() ->
    RandSec = util:rand(1, 10),
    NextT = date:next_diff(?holiday_check_erpire_time) + RandSec,
    ?DEBUG("距离检查【活动】下一超时数据时间[Diff:~w]", [NextT]),
    util:set_timer(expire_timer, NextT, {apply, {?MODULE, check_expire, []}}),
    ok.

%% @doc 暂存过期活动
dump_expire() ->
    Fun = fun(H = #holiday{}, Acc) ->
                  Data = holiday_lib:to_expire_data(H),
                  [Data | Acc];
              (H, Acc) ->
                  ?ERR("活动数据结构不匹配:~w", [H]),
                  Acc
          end,
    List = ets:foldl(Fun, [], ?ets_holiday),
    ets:insert(?holiday_expire_tab, List),
    dets:insert(?holiday_expire_tab, List),
    ok.

%% 判断活动开启
check_open(Holiday = #holiday{tbid = ?hd_3020_func_work_start, reward = Reward, bid = Bid, camp_id = CampId, start_time = StartTime}) ->
    case ets:lookup(holiday_data, Bid) of 
        [{Bid, CampId, Data}] ->
            ?INFO("活动已开启过,加载历史奖励,camp_id=~w bid=~w start_time=~w", [CampId, Bid, StartTime]),
            {ok, Holiday#holiday{reward = maps:get(reward, Data, Reward)}};
        _ ->
            case date:is_today(StartTime) of 
                true ->
                    ?INFO("活动首次开启,保存奖励信息,camp_id=~w bid=~w start_time=~w", [CampId, Bid, StartTime]),
                    d_ets_lib:save_d_ets(holiday_data, {Bid, CampId, #{reward => Reward}}),
                    {ok, Holiday};
                _ ->
                    ?ERR("开始时间不是今天 活动不再开启,camp_id=~w bid=~w start_time=~w", [CampId, Bid, StartTime]),
                    false 
            end
    end;
check_open(Holiday = #holiday{tbid = TBid, condition = Condition, bid = Bid, camp_id = CampId, start_time = StartTime})
    when TBid =:= ?hd_3010_func_drop orelse TBid =:= ?hd_3011_func_drop orelse TBid =:= ?hd_3012_func_drop orelse TBid =:= ?hd_3017_func_drop->
    %% 统计本服掉落活动真实开启时间, 用于计算掉落次数
    case ets:lookup(holiday_real_open_time, CampId) of
        [{CampId, _OpenTime}|_] ->
            skip;
        _ ->
            case check_condition(Condition) of
                true ->
                    Now = date:unixtime(zero),
                    ?INFO("活动首次开启,保存活动开启时间,camp_id=~w bid=~w start_time=~w, real_open_time=~w", [CampId, Bid, StartTime, Now]),
                    d_ets_lib:save_d_ets(holiday_real_open_time, {CampId, Now});
                _ ->
                    false
            end
    end,
    {ok, Holiday};
check_open(Holiday = #holiday{condition = Condition, bid = Bid, camp_id = CampId, start_time = StartTime})
    when CampId =:= 3003 orelse CampId =:= 3016 ->
    case check_condition(Condition) of
        true ->
            ?INFO("活动检测开启,加载历史奖励,camp_id=~w", [CampId]),
            {ok, Holiday};
        _ ->
            ?INFO("活动检测不开启,camp_id=~w", [CampId]),
            false
    end;
check_open(Holiday) ->
    {ok, Holiday}.

%% 掉落活动检测条件
check_condition([]) -> true;
check_condition([#condition{label = open_srv_day, val = Val} | Condition]) -> %% 限制必须是同一天才会报错,兼容外服数据，预防更出去的那天活动掉落被影响
    Time = get(open_day),
    case Time == Val of
        true -> check_condition(Condition);
        _ -> false
    end;
check_condition([#condition{label = open_srv_time, op = Op, val = Val} | Condition]) ->
    Time = sys_env:get(open_timestamp),
    case comp(Op, Time, Val) of
        true -> check_condition(Condition);
        _ -> false
    end;
check_condition([_|Condition]) -> check_condition(Condition).

%% 执行比较
comp(ue, Val, TargetVal) -> Val =/= TargetVal;
comp(eq, Val, TargetVal) -> Val =:= TargetVal;
comp(lt, Val, TargetVal) -> Val < TargetVal;
comp(gt, Val, TargetVal) -> Val > TargetVal;
comp(le, Val, TargetVal) -> Val =< TargetVal;
comp(ge, Val, TargetVal) -> Val >= TargetVal;
comp(include, L, TargetVal) -> lists:member(TargetVal, L);
comp(not_in, L, TargetVal) -> lists:member(TargetVal, L) =:= false.
