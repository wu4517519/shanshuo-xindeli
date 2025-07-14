%%----------------------------------------------------
%% 年兽
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian_mgr).
-behaviour(gen_server).
-export([
    update_data/2
    ,reload/0
    ,get_holiday_nian_val/0
    ,get_holiday_nian_update_time/0
    ,get_holiday_nian_timer_monster/0
    ,get_holiday_nian_timer_monster_rank/0
    ,get_holiday_nian/0
    ,get_holiday_nian_last_red_packet/0
    ,get_holiday_nian_gold_monster/0
    ,gm_commit_tribute/1
    ,get_max_val/1
    ,gm_operation/1
    ,gm_reset/0
    ,gm_gold_repair/0
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("holiday.hrl").
-include("holiday_nian.hrl").
-include("log.hrl").

%%gm重置
gm_reset() ->
    ets:delete_all_objects(holiday_nian),
    dets:delete_all_objects(holiday_nian),
    info(gm_reset).

%%gm提交贡品
gm_commit_tribute(Num) ->
    holiday_nian_mgr:info({commit_tribute, Num}).

%%gm操作
gm_operation(Type) ->
    case Type of
        1 ->
            info(update_event);
        2 ->
            info({gm_end_time, 1});
        3 ->
            info(gold_monster_update_time);
        _ ->
            info({gm_end_time, 2})
    end.

gm_gold_repair() ->
    info(gm_gold_repair).

%% @doc 保存年兽管理器数据
-spec update_data(#holiday_nian{}, ets|dets|all) -> ok.
update_data(G, ets) when is_record(G, holiday_nian) ->
    ets:insert(holiday_nian, G);
update_data(G, dets) when is_record(G, holiday_nian) ->
    dets:insert(holiday_nian, G);
update_data(G, all) when is_record(G, holiday_nian) ->
    ets:insert(holiday_nian, G),
    dets:insert(holiday_nian, G);
update_data(_, _) ->
    ok.

%% @doc 获取年兽管理器常规事件刷新次数 当前限时事件 红包刷新次数 红包剩余数量 限时年兽刷新次数 限时年兽过期时间戳 金色年兽过期时间戳
-spec get_holiday_nian_update_time() -> tuple() | false.
get_holiday_nian_update_time() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_nian{update_time = UpdateTime, timer_event_list = TimerEventList, red_packet_update_time = RedPacketUpdateTime,
            last_red_packet_num = LastRedPacketNum, timer_monster_time = TimerMonsterTime,
            timer_monster_end_unixtime = TimerMonsterEndUnixTime, gold_monster_end_unixtime = GoldMonsterEndUnixTime}] ->
            {UpdateTime, TimerEventList, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime};
        _ ->
            false
    end.

%% @doc 获取年兽管理器 红包剩余数量
-spec get_holiday_nian_last_red_packet() -> {pos_integer(), list()}| false.
get_holiday_nian_last_red_packet() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_nian{last_red_packet_num = LastRedPacketNum, red_packet_information = RedPacketInformation}] ->
            {LastRedPacketNum, RedPacketInformation};
        _ ->
            false
    end.

%% @doc 获取年兽管理器当前进度值和最大值
-spec get_holiday_nian_val() -> tuple() | false.
get_holiday_nian_val() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_nian{val = Val, red_packet_radio = RedPacketRadio}] ->
            MaxVal = get_max_val(RedPacketRadio),
            {Val, MaxVal};
        _ ->
            false
    end.

%% @doc 获取年兽管理器限时年兽次数和过期时间戳
-spec get_holiday_nian_timer_monster() -> tuple() | false.
get_holiday_nian_timer_monster() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_nian{timer_monster_time = Time, timer_monster_end_unixtime = EndUnixTime}] ->
            {Time, EndUnixTime};
        _ ->
            false
    end.

%% @doc 获取年兽管理器金色年兽过期时间戳
-spec get_holiday_nian_gold_monster() -> tuple() | false.
get_holiday_nian_gold_monster() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_nian{gold_monster_end_unixtime = GoldMonsterEndUnixTime}] ->
            GoldMonsterEndUnixTime;
        _ ->
            false
    end.

%% @doc 获取年兽管理器限时年兽伤害排行榜
-spec get_holiday_nian_timer_monster_rank() -> tuple() | false.
get_holiday_nian_timer_monster_rank() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_nian{timer_monster_rank = TimerMonsterRank, gold_monster_rank = GoldMonsterRank}] ->
            {TimerMonsterRank, GoldMonsterRank};
        _ ->
            false
    end.

%% @doc 获取年兽管理器
-spec get_holiday_nian() -> #holiday_nian{} | false.
get_holiday_nian() ->
    case catch ets:lookup(holiday_nian, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [Holiday_nian = #holiday_nian{}] ->
            Holiday_nian;
        _ ->
            false
    end.

%% @doc 重载年兽管理器
-spec reload() -> ok.
reload() ->
    info(reload),
    ok.

%% @doc 同步操作处理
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
    dets:open_file(holiday_nian, [{file, "./dets/holiday_nian.dets"}, {keypos, #holiday_nian.platform_zone}]),
    ets:new(holiday_nian, [set, named_table, public, {keypos, #holiday_nian.platform_zone}]),
    %%版本转换
    case dets:first(holiday_nian) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(holiday_nian,
                fun(C) ->
                    case holiday_nian_ver:do_mgr(C) of
                        {false, Reason} ->
                            ?ERR("年兽活动管理器数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            update_data(NewC, all),
                            continue
                    end
                end
            )
    end,
    State =
        case get_holiday_nian() of
            HolidayNian = #holiday_nian{} ->
                HolidayNian;
            _ ->
                #holiday_nian{platform_zone = {sys_env:get(platform), sys_env:get(zone_id)}}
        end,
    update_data(State, all),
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
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 玩家领取红包事件
do_handle_call({get_red_packet, Id, Name, FaceId, AvatarBid, RewardList}, _From, Nian = #holiday_nian{camp_id = CampId, last_red_packet_num = LastRedPacketNum,
    update_time = UpdateTime, timer_event_list = TimerEvent, red_packet_update_time = RedPacketUpdateTime, red_packet_information = RedPackerInformation,
    timer_monster_time = TimerMonsterTime, timer_monster_end_unixtime = TimerMonsterEndUnixtime, gold_monster_end_unixtime = GoldMonsterEndUnixTime,
    red_packet_radio = RedPacketRadio}) ->
    {Reply, NewNian1} =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                case LastRedPacketNum > 0 of
                    %%全服还剩余有红包
                    true ->
                        NewLastRedPacketNum = LastRedPacketNum - 1,
                        NewRedPackerInformation = [{Id, Name, FaceId, AvatarBid, RewardList, date:unixtime()} | RedPackerInformation],
                        NewNian = Nian#holiday_nian{last_red_packet_num = NewLastRedPacketNum, red_packet_information = NewRedPackerInformation},
                        DisplayNum = ?holiday_nian_red_packet_display_num,
                        %%推送红包领取情况
                        PushInformation = lists:sublist(lists:reverse(lists:keysort(6, NewRedPackerInformation)), DisplayNum),
                        case NewLastRedPacketNum > 0 of
                            true ->
                               ok;
                            %%全服红包刚好领取完需要给玩家刷事件 清空红包
                            _ ->
                                role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, TimerEvent, RedPacketUpdateTime, NewLastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixtime, GoldMonsterEndUnixTime}]})
                        end,
                        %%需要先保存再广播28200
                        update_data(NewNian, all),
                        role_group:apply(world, {holiday_nian, push, [28200]}),
                        {{ok, PushInformation, NewLastRedPacketNum, RedPacketRadio}, NewNian};
                    _ ->
                        {{false, ?T("红包剩余数量不足"), RedPackerInformation, LastRedPacketNum, RedPacketRadio}, Nian}
                end;
            _ ->
                {{false, ?T("不在活动期间内"), RedPackerInformation, LastRedPacketNum, RedPacketRadio}, Nian}
        end,
    {reply, Reply, NewNian1};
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

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 活动初始化（针对服务器启动的时候）
%%do_handle_info(init, Nain = #holiday_nian{camp_id = CampId, timer_event_list = TimerEventList, timer_monster_end_unixtime = TimerMonsterEndUnixTime}) ->
%%    NewNain1 =
%%        case holiday_lib:get_open_holiday([?hd_997010_nian]) of
%%            #holiday{camp_id = CampId} ->
%%                case lists:member(?holiday_nian_red_packet_timer_monster, TimerEventList) of
%%                    true ->
%%                        Now = date:unixtime(),
%%                        LastTime = max(1, TimerMonsterEndUnixTime - Now),
%%                        erlang:send_after(LastTime * 1000, self(), timer_monster_end_time);
%%                    _ ->
%%                        ok
%%                end,
%%                Nain;
%%            #holiday{camp_id = NewCampId} ->
%%                UpdateTimeList = ?holiday_nian_update_time,
%%                Now = date:unixtime(),
%%                TodayNow = max(0, Now - date:unixtime({zero, Now})),
%%                UpdateTime = length([1 || {_, UpdateUnixtime} <- UpdateTimeList, TodayNow >= UpdateUnixtime]),
%%                role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, [], 0, 0, 0, 0}]}),
%%                NextTime = get_next_update_time(),
%%                erlang:send_after(NextTime * 1000, self(), update_event),
%%                NewNain = Nain#holiday_nian{camp_id = NewCampId, platform_zone = {sys_env:get(platform), sys_env:get(zone_id)},
%%                    update_time = UpdateTime, val = 0, timer_event_list = [], last_red_packet_num = 0, red_packet_update_time = 0,
%%                    timer_monster_time = 0, timer_monster_end_unixtime = 0, timer_monster_rank = []},
%%                NewNain;
%%            _ ->
%%                Nain
%%        end,
%%    update_data(NewNain1, all),
%%    {noreply, NewNain1};
%% 活动重载
do_handle_info(reload, Nain = #holiday_nian{camp_id = CampId}) ->
    NewNain1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                %%处理正常重载 特殊处理重启服务器的情况 需要重新加载定时器
                do_handle_normal_reload(Nain),
                Nain;
            #holiday{camp_id = NewCampId} ->
                %%常规事件刷新
                UpdateTimeList = ?holiday_nian_update_time,
                Now = date:unixtime(),
                TodayNow = max(0, Now - date:unixtime({zero, Now})),
                UpdateTime = length([1 || {_, UpdateUnixtime} <- UpdateTimeList, TodayNow >= UpdateUnixtime]),
                %%第一次刷新
                role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, [], 0, 0, 0, 0, 0}]}),
                %%处理下一次常规事件刷新定时器
                NextTime = get_next_update_time(),
                case get(update_event) of
                    EventOldRef when is_reference(EventOldRef) ->
                        erlang:cancel_timer(EventOldRef);
                    _ ->
                        skip
                end,
                put(update_event, erlang:send_after(NextTime * 1000, self(), update_event)),

                %%金色年兽做定时器
                ST = ?holiday_nian_gold_nian_appears,
                GoldMonsterUpdateTime = date:parse_time(ST),
                case get(gold_monster_update_time) of
                    GoldOldRef when is_reference(GoldOldRef) ->
                        erlang:cancel_timer(GoldOldRef);
                    _ ->
                        skip
                end,
                put(gold_monster_update_time, erlang:send_after(max(1, GoldMonsterUpdateTime - Now) * 1000, self(), gold_monster_update_time)),

                OpenSrvDay = date:open_srv_day(),
                RedPacketRadio1 =
                case holiday_nian_data:get_red_packet_radio(OpenSrvDay) of
                    RedPacketRadio when is_integer(RedPacketRadio) ->
                        RedPacketRadio;
                    _ ->
                        1000
                end,

                %%增加自增长定时器
                case get(add_val) of
                    ValOldRef when is_reference(ValOldRef) ->
                        erlang:cancel_timer(ValOldRef);
                    _ ->
                        skip
                end,
                put(add_val, erlang:send_after(?make_progress_check_cd * 1000, self(), add_val)),
                ?INFO("reload:~w ==> ~w", [CampId, NewCampId]),

                %%数据初始化
                NewNain = Nain#holiday_nian{camp_id = NewCampId, platform_zone = {sys_env:get(platform), sys_env:get(zone_id)},
                    update_time = UpdateTime, val = 0, timer_event_list = [], last_red_packet_num = 0, red_packet_update_time = 0, red_packet_information = [],
                    timer_monster_time = 0, timer_monster_end_unixtime = 0, timer_monster_rank = [], gold_monster_rank = [], gold_monster_end_unixtime = 0, red_packet_radio = RedPacketRadio1},
                NewNain;
            _ ->
                Nain
        end,
    update_data(NewNain1, all),
    {noreply, NewNain1};
%%自增长增加进度值
do_handle_info(add_val, Nian = #holiday_nian{camp_id = CampId, red_packet_radio = RedPacketRadio, val = Val,
    timer_monster_end_unixtime = TimerMonsterEndUnixTime, timer_event_list = TimerEventList}) ->
    case get(add_val) of
        ValOldRef when is_reference(ValOldRef) ->
            erlang:cancel_timer(ValOldRef);
        _ ->
            skip
    end,
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId, start_time = StartTime} ->
                    put(add_val, erlang:send_after(?make_progress_check_cd * 1000, self(), add_val)),
                case lists:member(?holiday_nian_timer_monster_group_id, TimerEventList) of
                    %%在刷限时年兽 不处理
                    true ->
                        Nian;
                    _ ->
                        Now = date:unixtime(),
                        CdTime = ?make_progress_cd * ?hour_s,
                        MaxVal = get_max_val(RedPacketRadio),
                        case TimerMonsterEndUnixTime of
                            %%没刷新限时年兽  且活动开启后48小时都没刷过 就处理
                            0 when (Now - StartTime) >= CdTime ->
                                %%算出现在的目标值
                                UpdateTime = (Now - StartTime - CdTime) div ?hour_s,
                                GoalVal = round(UpdateTime * ?make_progress_value / 1000 * MaxVal),
                                case Val >= GoalVal of
                                    %%超过目标值 不处理
                                    true ->
                                        Nian;
                                    _ ->
                                        %%直接赋目标值
                                        NewVal = min(MaxVal, GoalVal),
                                        ValNian = Nian#holiday_nian{val = NewVal},
                                        NewNian = tribute_event(ValNian, Val, NewVal),
                                        update_data(NewNian, all),
                                        role_group:apply(world, {holiday_nian, push, [28200]}),
                                        NewNian
                                end;
                            0 ->
                                Nian;
                            %%刷过限时年兽  但距离上次过期超过48小时 处理
                            _ when (Now - TimerMonsterEndUnixTime) >= CdTime ->
                                %%算出现在的目标值
                                UpdateTime = (Now - TimerMonsterEndUnixTime - CdTime) div ?hour_s,
                                GoalVal = round(UpdateTime * ?make_progress_value / 1000 * MaxVal),
                                case Val >= GoalVal of
                                    %%超过目标值 不处理
                                    true ->
                                        Nian;
                                    _ ->
                                        %%直接赋目标值
                                        NewVal = min(MaxVal, GoalVal),
                                        ValNian = Nian#holiday_nian{val = NewVal},
                                        NewNian = tribute_event(ValNian, Val, NewVal),
                                        update_data(NewNian, all),
                                        role_group:apply(world, {holiday_nian, push, [28200]}),
                                        NewNian
                                end;
                            _ ->
                                Nian
                        end
                end;
            _ ->
                Nian
        end,
    {noreply, NewNian1};
%%刷新常规事件
do_handle_info(update_event, Nian = #holiday_nian{camp_id = CampId, update_time = UpdateTime, timer_event_list = TimerEvent,
    red_packet_update_time = RedPacketUpdateTime, last_red_packet_num = LastRedPacketNum,
    timer_monster_time = TimerMonsterTime, timer_monster_end_unixtime = TimerMonsterEndUnxitime, gold_monster_end_unixtime = GoldMonsterEndUnixTime}) ->
    case get(update_event) of
        EventOldRef when is_reference(EventOldRef) ->
            erlang:cancel_timer(EventOldRef);
        _ ->
            skip
    end,
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                NewUpdateTime = UpdateTime + 1,
                role_group:apply(world, {holiday_nian, update_event, [{NewUpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime}]}),
                NextTime = get_next_update_time(),
                put(update_event, erlang:send_after(NextTime * 1000, self(), update_event)),
                NewNian = Nian#holiday_nian{update_time = NewUpdateTime},
                NewNian;
            _ ->
                Nian
        end,
    update_data(NewNian1, all),
    {noreply, NewNian1};
%%提交贡品
do_handle_info({commit_tribute, AddNum}, Nian = #holiday_nian{camp_id = CampId, val = Val, red_packet_radio = RedPacketRadio}) ->
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                MaxVal = get_max_val(RedPacketRadio),
                case Val >= MaxVal of
                    true ->
                        Nian;
                    _ ->
                        NewVal = min(MaxVal, Val + AddNum),
                        ValNian = Nian#holiday_nian{val = NewVal},
                        NewNian = tribute_event(ValNian, Val, NewVal),
                        update_data(NewNian, all),
                        role_group:apply(world, {holiday_nian, push, [28200]}),
                        NewNian
                end;
            _ ->
                Nian
        end,
    {noreply, NewNian1};
%%限时年兽事件过期
do_handle_info(timer_monster_end_time, Nain = #holiday_nian{camp_id = CampId, update_time = UpdateTime, timer_event_list = TimerEvent,
    red_packet_update_time = RedPacketUpdateTime, last_red_packet_num = LastRedPacketNum, red_packet_radio = OldRedPacketRadio,
    timer_monster_time = TimerMonsterTime, timer_monster_end_unixtime = TimerMonsterEndUnxitime, gold_monster_end_unixtime = GoldMonsterEndUnixTime}) ->
    case get(timer_monster_end_time) of
        OldRef when is_reference(OldRef) ->
            erlang:cancel_timer(OldRef);
        _ ->
            skip
    end,
    NewNian1 =
    case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            Now = date:unixtime(),
            case lists:member(?holiday_nian_timer_monster_group_id, TimerEvent) of
                true when Now >= TimerMonsterEndUnxitime ->
                    NewRedPacketRadio = get_new_red_packet_radio(Now, OldRedPacketRadio),
                    NewVal = 0,
                    NewTimerEventList = lists:delete(?holiday_nian_timer_monster_group_id, TimerEvent),
                    NewNian = Nain#holiday_nian{val = NewVal, timer_event_list = NewTimerEventList, red_packet_radio = NewRedPacketRadio},
                    %%需要先保存在广播28200
                    update_data(NewNian, all),
                    role_group:apply(world, {holiday_nian, push, [28200]}),
                    role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, NewTimerEventList, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime}]}),
                    NewNian;
                true ->
                    put(timer_monster_end_time, erlang:send_after(max(1, TimerMonsterEndUnxitime - Now) * 1000, self(), timer_monster_end_time)),
                    Nain;
                _ ->
                    Nain
            end;
        _ ->
            Nain
    end,
    {noreply, NewNian1};
%%限时年兽上排行榜
do_handle_info({timer_monster_rank, RId, RoleLev, FaceId, AvatarBid, Name, Power, Dps}, Nian = #holiday_nian{camp_id = CampId, timer_event_list = TimerEvent,
    timer_monster_rank = TimerMonsterRank, timer_monster_end_unixtime = TimerMonsterEndUnxitime}) ->
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                Now = date:unixtime(),
                case lists:member(?holiday_nian_timer_monster_group_id, TimerEvent) of
                    true when Now < TimerMonsterEndUnxitime ->
                        case lists:keyfind(RId, #role_monster_rank.r_id, TimerMonsterRank) of
                            RoleRank = #role_monster_rank{dps = OldDps} ->
                                NewDps = OldDps + Dps,
                                NewRoleRank = RoleRank#role_monster_rank{dps = NewDps, unixtime = Now},
                                AddTimerMonsterRank = lists:keyreplace(RId, #role_monster_rank.r_id, TimerMonsterRank, NewRoleRank),
                                NewDpsList = rank_dps(AddTimerMonsterRank),
                                NewNian = Nian#holiday_nian{timer_monster_rank = NewDpsList},
                                update_data(NewNian, all),
                                %%排行榜前3有变动要推送
                                case lists:keyfind(RId, #role_monster_rank.r_id, NewDpsList) of
                                    #role_monster_rank{rank = NewRank} when NewRank < 4 ->
                                        role_group:apply(world, {holiday_nian, push, [28213, {1, 0}]});
                                    _ ->
                                        skip
                                end,
                                NewNian;
                            _ ->
                                RoleRank = #role_monster_rank{r_id = RId, lev = RoleLev, face_id = FaceId, avatar_bid = AvatarBid, name = Name, power = Power, dps = Dps, unixtime = Now},
                                AddTimerMonsterRank = [RoleRank | TimerMonsterRank],
                                NewDpsList = rank_dps(AddTimerMonsterRank),
                                NewNian = Nian#holiday_nian{timer_monster_rank = NewDpsList},
                                update_data(NewNian, all),
                                %%排行榜前3有变动要推送
                                case lists:keyfind(RId, #role_monster_rank.r_id, NewDpsList) of
                                    #role_monster_rank{rank = NewRank} when NewRank < 4 ->
                                        role_group:apply(world, {holiday_nian, push, [28213, {1, 0}]});
                                    _ ->
                                        skip
                                end,
                                NewNian
                        end;
                    _ ->
                        Nian
                end;
            _ ->
                Nian
        end,
    {noreply, NewNian1};
%%刷新金色年兽
do_handle_info(gold_monster_update_time, Nian = #holiday_nian{camp_id = CampId, update_time = UpdateTime, timer_event_list = TimerEvent,
    red_packet_update_time = RedPacketUpdateTime, last_red_packet_num = LastRedPacketNum,
    timer_monster_time = TimerMonsterTime, timer_monster_end_unixtime = TimerMonsterEndUnxitime,
    gold_monster_end_unixtime = GoldMonsterEndUnixTime}) ->
    case get(gold_monster_update_time) of
        OldRef when is_reference(OldRef) ->
            erlang:cancel_timer(OldRef);
        _ ->
            skip
    end,
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} when GoldMonsterEndUnixTime =:= 0 ->
                case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent) of
                    true ->
                        Nian;
                    _ when GoldMonsterEndUnixTime =:= 0 ->
                        NewTimerEvent = [?holiday_nian_gold_monster_group_id | TimerEvent],
                        SaveTime = ?holiday_nian_gold_monster_time,
                        NewGoldMonsterEndUnixTime = SaveTime + date:unixtime(),
                        NewNian = Nian#holiday_nian{timer_event_list = NewTimerEvent, gold_monster_rank = [], gold_monster_end_unixtime = NewGoldMonsterEndUnixTime},
                        role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, NewTimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, NewGoldMonsterEndUnixTime}]}),
                        case get(gold_monster_end_time) of
                            OldRef1 when is_reference(OldRef1) ->
                                erlang:cancel_timer(OldRef1);
                            _ ->
                                skip
                        end,
                        put(gold_monster_end_time, erlang:send_after(SaveTime * 1000, self(), gold_monster_end_time)),
                        ?INFO("gold_monster_update_time:~w", [CampId]),
                        NewNian;
                    _ ->
                        Nian
                end;
            _ ->
                Nian
        end,
    update_data(NewNian1, all),
    {noreply, NewNian1};
%%金色年兽事件过期
do_handle_info(gold_monster_end_time, Nain = #holiday_nian{camp_id = CampId, update_time = UpdateTime, timer_event_list = TimerEvent,
    red_packet_update_time = RedPacketUpdateTime, last_red_packet_num = LastRedPacketNum, timer_monster_time = TimerMonsterTime,
    timer_monster_end_unixtime = TimerMonsterEndUnxitime, gold_monster_end_unixtime = GoldMonsterEndUnixTime, gold_monster_rank = GoldMonsterRank}) ->
    case get(gold_monster_end_time) of
        OldRef when is_reference(OldRef) ->
            erlang:cancel_timer(OldRef);
        _ ->
            skip
    end,
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                Now = date:unixtime(),
                case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent) of
                    true when Now >= GoldMonsterEndUnixTime ->
                        NewTimerEventList = lists:delete(?holiday_nian_gold_monster_group_id, TimerEvent),
                        NewNian = Nain#holiday_nian{timer_event_list = NewTimerEventList},
                        role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, NewTimerEventList, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime}]}),
                        gold_monster_rank_count(GoldMonsterRank),
                        ?INFO("gold_monster_end_time:~w", [CampId]),
                        NewNian;
                    true ->
                        put(gold_monster_end_time, erlang:send_after(max(1, GoldMonsterEndUnixTime - Now) * 1000, self(), gold_monster_end_time)),
                        Nain;
                    _ ->
                        Nain
                end;
            _ ->
                Nain
        end,
    update_data(NewNian1, all),
    {noreply, NewNian1};
%%金色年兽上排行榜
do_handle_info({gold_monster_rank, RId, RoleLev, FaceId, AvatarBid, Name, Power, Dps}, Nian = #holiday_nian{camp_id = CampId, timer_event_list = TimerEvent,
    gold_monster_rank = GoldMonsterRank, gold_monster_end_unixtime = GoldMonsterEndUnxitime}) ->
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                Now = date:unixtime(),
                case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent) of
                    true when Now < GoldMonsterEndUnxitime ->
                        case lists:keyfind(RId, #role_monster_rank.r_id, GoldMonsterRank) of
                            RoleRank = #role_monster_rank{dps = OldDps} ->
                                NewDps = OldDps + Dps,
                                NewRoleRank = RoleRank#role_monster_rank{dps = NewDps, unixtime = Now},
                                AddGoldMonsterRank = lists:keyreplace(RId, #role_monster_rank.r_id, GoldMonsterRank, NewRoleRank),
                                NewDpsList = rank_dps(AddGoldMonsterRank),
                                NewNian = Nian#holiday_nian{gold_monster_rank = NewDpsList},
                                update_data(NewNian, all),
                                %%排行榜前3有变动要推送
                                case lists:keyfind(RId, #role_monster_rank.r_id, NewDpsList) of
                                    #role_monster_rank{rank = NewRank} when NewRank < 4 ->
                                        role_group:apply(world, {holiday_nian, push, [28213, {2, 0}]});
                                    _ ->
                                        skip
                                end,
                                NewNian;
                            _ ->
                                RoleRank = #role_monster_rank{r_id = RId, lev = RoleLev, face_id = FaceId, avatar_bid = AvatarBid, name = Name, power = Power, dps = Dps, unixtime = Now},
                                AddGoldMonsterRank = [RoleRank | GoldMonsterRank],
                                NewDpsList = rank_dps(AddGoldMonsterRank),
                                NewNian = Nian#holiday_nian{gold_monster_rank = NewDpsList},
                                update_data(NewNian, all),
                                %%排行榜前3有变动要推送
                                case lists:keyfind(RId, #role_monster_rank.r_id, NewDpsList) of
                                    #role_monster_rank{rank = NewRank} when NewRank < 4 ->
                                        role_group:apply(world, {holiday_nian, push, [28213, {2, 0}]});
                                    _ ->
                                        skip
                                end,
                                NewNian
                        end;
                    _ ->
                        Nian
                end;
            _ ->
                Nian
        end,
    {noreply, NewNian1};
%%金色年兽上排行榜
do_handle_info({gold_monster_rank, RId, RoleLev, FaceId, AvatarBid, Name, Power, Dps, AccDps}, Nian = #holiday_nian{camp_id = CampId, timer_event_list = TimerEvent,
    gold_monster_rank = GoldMonsterRank, gold_monster_end_unixtime = GoldMonsterEndUnxitime}) ->
    NewNian1 =
        case holiday_lib:get_open_holiday([?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                Now = date:unixtime(),
                case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent) of
                    true when Now < GoldMonsterEndUnxitime ->
                        case lists:keyfind(RId, #role_monster_rank.r_id, GoldMonsterRank) of
                            RoleRank = #role_monster_rank{dps = OldDps} -> %% 原来在榜上
                                NewDps = max(OldDps + Dps, AccDps),
                                NewRoleRank = RoleRank#role_monster_rank{dps = NewDps, unixtime = Now},
                                AddGoldMonsterRank = lists:keyreplace(RId, #role_monster_rank.r_id, GoldMonsterRank, NewRoleRank),
                                NewDpsList = rank_dps(AddGoldMonsterRank),
                                NewNian = Nian#holiday_nian{gold_monster_rank = NewDpsList},
                                update_data(NewNian, all),
                                %%排行榜前3有变动要推送
                                case lists:keyfind(RId, #role_monster_rank.r_id, NewDpsList) of
                                    #role_monster_rank{rank = NewRank} when NewRank < 4 ->
                                        role_group:apply(world, {holiday_nian, push, [28213, {2, 0}]});
                                    _ ->
                                        skip
                                end,
                                NewNian;
                            _ ->  %% 之前并不在榜上
                                RoleRank = #role_monster_rank{r_id = RId, lev = RoleLev, face_id = FaceId, avatar_bid = AvatarBid, name = Name, power = Power, dps = AccDps, unixtime = Now},
                                AddGoldMonsterRank = [RoleRank | GoldMonsterRank],
                                NewDpsList = rank_dps(AddGoldMonsterRank),
                                NewNian = Nian#holiday_nian{gold_monster_rank = NewDpsList},
                                update_data(NewNian, all),
                                %%排行榜前3有变动要推送
                                case lists:keyfind(RId, #role_monster_rank.r_id, NewDpsList) of
                                    #role_monster_rank{rank = NewRank} when NewRank < 4 ->
                                        role_group:apply(world, {holiday_nian, push, [28213, {2, 0}]});
                                    _ ->
                                        skip
                                end,
                                NewNian
                        end;
                    _ ->
                        Nian
                end;
            _ ->
                Nian
        end,
    {noreply, NewNian1};
%%gm命令年兽事件过期
do_handle_info({gm_end_time, Type}, Nain = #holiday_nian{update_time = UpdateTime, timer_event_list = TimerEvent,
    red_packet_update_time = RedPacketUpdateTime, last_red_packet_num = LastRedPacketNum, timer_monster_time = TimerMonsterTime,
    timer_monster_end_unixtime = TimerMonsterEndUnxitime, gold_monster_end_unixtime = GoldMonsterEndUnixTime, gold_monster_rank = GoldMonsterRank}) ->
    NewNian1 =
    case Type of
        1 ->
            case get(timer_monster_end_time) of
                OldRef when is_reference(OldRef) ->
                    erlang:cancel_timer(OldRef);
                _ ->
                    skip
            end,
            NewVal = 0,
            NewTimerEventList = lists:delete(?holiday_nian_timer_monster_group_id, TimerEvent),
            NewNian = Nain#holiday_nian{val = NewVal, timer_event_list = NewTimerEventList},
            role_group:apply(world, {holiday_nian, push, [28200]}),
            role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, NewTimerEventList, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime}]}),
            NewNian;
        _ ->
            case get(gold_monster_end_time) of
                OldRef when is_reference(OldRef) ->
                    erlang:cancel_timer(OldRef);
                _ ->
                    skip
            end,
            NewTimerEventList = lists:delete(?holiday_nian_gold_monster_group_id, TimerEvent),
            NewNian = Nain#holiday_nian{timer_event_list = NewTimerEventList},
            role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, NewTimerEventList, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime}]}),
            gold_monster_rank_count(GoldMonsterRank),
            NewNian
    end,
    update_data(NewNian1, all),
    {noreply, NewNian1};
%%gm重置
do_handle_info(gm_reset, Nain) ->
    NewNian = Nain#holiday_nian{camp_id = 0, platform_zone = {sys_env:get(platform), sys_env:get(zone_id)},
        update_time = 0, val = 0, timer_event_list = [], last_red_packet_num = 0, red_packet_update_time = 0, red_packet_information = [],
        timer_monster_time = 0, timer_monster_end_unixtime = 0, timer_monster_rank = [], gold_monster_rank = [], gold_monster_end_unixtime = 0},
    update_data(NewNian, all),
    {noreply, NewNian};

%% 金色年兽重载
do_handle_info(gm_gold_repair, Nain = #holiday_nian{timer_event_list = TimerEvent, gold_monster_end_unixtime = EndTime}) ->
    Now = date:unixtime(),
    case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent) of
        false when EndTime > Now ->
            NewTimerEvent = [?holiday_nian_gold_monster_group_id| TimerEvent],
            NewNain = Nain#holiday_nian{timer_event_list = NewTimerEvent},
            update_data(NewNain, all),
            ?INFO("gm_gold_repair"),
            {noreply, NewNain};
        _ ->
            {noreply, Nain}
    end;

%% 执行异步方法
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

%% @doc 获得进度值最大值
-spec get_max_val(pos_integer()) -> pos_integer().
get_max_val(RedPacketRadio) ->
    ValList = holiday_nian_data:get_all_val(),
    MaxVal = lists:max(ValList),
    RealVal = round(MaxVal * RedPacketRadio / 1000),
    RealVal.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%%获得下次刷新剩余的时间
get_next_update_time() ->
    UpdateTimeList = ?holiday_nian_update_time,
    Now = date:unixtime(),
    TodayNow = max(0, Now - date:unixtime({zero, Now})),
    UpdateTime = [UpdateUnixtime || {_, UpdateUnixtime} <- UpdateTimeList, TodayNow < UpdateUnixtime],
    MinUnixTime1 =
    case lists:sort(UpdateTime) of
        [MinUnixTime | _] ->
            MinUnixTime;
        _ ->
            [{_, MinUnixTime} | _] = lists:keysort(2, UpdateTimeList),
            ?day_s + MinUnixTime
    end,
    LastTime = max(0, MinUnixTime1 - TodayNow),
    LastTime.

%%得到限时事件的刷新
tribute_event(Nain = #holiday_nian{update_time = UpdateTime, timer_event_list = TimerEvent0, red_packet_update_time = OldRedPacketUpdateTime, last_red_packet_num = OldLastRedPacketNum,
    timer_monster_time = OldTimerMonsterTime, timer_monster_end_unixtime = OldTimerMonsterEndUnixtime, gold_monster_end_unixtime = GoldMonsterEndUnixTime,
    red_packet_radio = RedPacketRadio},
    Val, NewVal) ->
    MaxVal = get_max_val(RedPacketRadio),
    %%判断进度值是否满了 满了就刷限时年兽
    TimerMonsterFlag =
        case Val < MaxVal andalso NewVal >= MaxVal of
            true ->
                ?true;
            _ ->
                ?false
        end,
    %%判断是否有红包事件
    RedPacketFlag =
        case [1 || {DataVal, ?true} <- holiday_nian_data:get_tribute(), Val < round(DataVal * RedPacketRadio / 1000), NewVal >= round(DataVal * RedPacketRadio / 1000)] of
            [] ->
                ?false;
            _ ->
                ?true
        end,
    TimerEvent1 = 
    case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent0) of 
         true -> [?holiday_nian_gold_monster_group_id];
         _ -> [] 
    end,
    case {TimerMonsterFlag, RedPacketFlag} of
        %%需要刷限时年兽和红包事件
        {?true, ?true} ->
            %%限时事件类型
            TimerEvent = [?holiday_nian_timer_monster_group_id, ?holiday_nian_red_packet_gruop_id | TimerEvent1],
            %%红包初始化
            NewRedPacketUpdateTime = OldRedPacketUpdateTime + 1,
            RedPacketMaxNum = ?holiday_nian_red_packet_max_num,
            NewLastRedPacketNum = round(RedPacketMaxNum * RedPacketRadio / 1000),
            %%限时年兽初始化
            NewTimerMonsterTime = OldTimerMonsterTime + 1,
            SaveTime = ?holiday_nian_timer_monster_time,
            NewTimerMonsterEndUnixtime = SaveTime + date:unixtime(),
            NewNian = Nain#holiday_nian{timer_event_list = TimerEvent, last_red_packet_num = NewLastRedPacketNum, red_packet_update_time = NewRedPacketUpdateTime, red_packet_information = [],
                timer_monster_time = NewTimerMonsterTime, timer_monster_end_unixtime = NewTimerMonsterEndUnixtime, timer_monster_rank = []},
            %%广播刷事件
            role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, TimerEvent, NewRedPacketUpdateTime, NewLastRedPacketNum, NewTimerMonsterTime, NewTimerMonsterEndUnixtime, GoldMonsterEndUnixTime}]}),
            %%限时年兽过期定时器
            case get(timer_monster_end_time) of
                OldRef when is_reference(OldRef) ->
                    erlang:cancel_timer(OldRef);
                _ ->
                    skip
            end,
            put(timer_monster_end_time, erlang:send_after(SaveTime * 1000, self(), timer_monster_end_time)),
            ?INFO("tribute_event==~w", [TimerEvent]),
            NewNian;
        %%只刷限时年兽事件
        {?true, ?false} ->
            TimerEvent = [?holiday_nian_timer_monster_group_id | TimerEvent1],
            NewTimerMonsterTime = OldTimerMonsterTime + 1,
            SaveTime = ?holiday_nian_timer_monster_time,
            NewTimerMonsterEndUnixtime = SaveTime + date:unixtime(),
            NewNian = Nain#holiday_nian{timer_event_list = TimerEvent, timer_monster_time = NewTimerMonsterTime, timer_monster_end_unixtime = NewTimerMonsterEndUnixtime, timer_monster_rank = []},
            role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, TimerEvent, OldRedPacketUpdateTime, OldLastRedPacketNum, NewTimerMonsterTime, NewTimerMonsterEndUnixtime, GoldMonsterEndUnixTime}]}),
            case get(timer_monster_end_time) of
                OldRef when is_reference(OldRef) ->
                    erlang:cancel_timer(OldRef);
                _ ->
                    skip
            end,
            put(timer_monster_end_time, erlang:send_after(SaveTime * 1000, self(), timer_monster_end_time)),
            ?INFO("tribute_event==~w", [TimerEvent]),
            NewNian;
        %%只刷红包事件
        {?false, ?true} ->
            TimerEvent = [?holiday_nian_red_packet_gruop_id | TimerEvent1],
            NewRedPacketUpdateTime = OldRedPacketUpdateTime + 1,
            RedPacketMaxNum = ?holiday_nian_red_packet_max_num,
            NewLastRedPacketNum = round(RedPacketMaxNum * RedPacketRadio / 1000),
            NewNian = Nain#holiday_nian{timer_event_list = TimerEvent, last_red_packet_num = NewLastRedPacketNum, red_packet_update_time = NewRedPacketUpdateTime, red_packet_information = []},
            role_group:apply(world, {holiday_nian, update_event, [{UpdateTime, TimerEvent, NewRedPacketUpdateTime, NewLastRedPacketNum, OldTimerMonsterTime, OldTimerMonsterEndUnixtime, GoldMonsterEndUnixTime}]}),
            ?INFO("tribute_event==~w", [TimerEvent]),
            NewNian;
        %%什么事件都不用刷
        _ ->
            Nain
    end.

%%处理正常重载 特殊处理重启服务器的情况 需要重新加载定时器
do_handle_normal_reload(#holiday_nian{timer_event_list = TimerEventList, timer_monster_end_unixtime = TimerMonsterEndUnixTime, gold_monster_end_unixtime = GoldMonsterEndUnixTime}) ->
    Now = date:unixtime(),

    %%判断常规事件记时器是否正常
    case get(update_event) of
        %%计时器无效，说明服务器重启过 需要重新加载定时器
        undefined ->
            NextTime = get_next_update_time(),
            put(update_event, erlang:send_after(NextTime * 1000, self(), update_event));
        _ ->
            skip
    end,

    %%判断是否在刷限时年兽的期间
    case lists:member(?holiday_nian_timer_monster_group_id, TimerEventList) of
        true ->
            case get(timer_monster_end_time) of
                %%在限时年兽刷新的期间但计时器无效，说明重启过 需重新加载超时计时器
                undefined ->
                    TimerLastTime = max(1, TimerMonsterEndUnixTime - Now),
                    put(timer_monster_end_time, erlang:send_after(TimerLastTime * 1000, self(), timer_monster_end_time));
                _ ->
                    skip
            end;
        %%否就跳过
        _ ->
            ok
    end,

    %%判断是否在刷金色年兽的期间
    case lists:member(?holiday_nian_gold_monster_group_id, TimerEventList) of
        true ->
            case get(gold_monster_end_time) of
                %%在金色年兽刷新的期间但计时器无效，说明重启过 需重新加载超时计时器
                undefined ->
                    GoldLastTime = max(1, GoldMonsterEndUnixTime - Now),
                    put(gold_monster_end_time, erlang:send_after(GoldLastTime * 1000, self(), gold_monster_end_time));
                _ ->
                    skip
            end;
        _ when GoldMonsterEndUnixTime =:= 0 ->
            case get(gold_monster_update_time) of
                %%说明没有刷过金色年兽并且计时器失效 (应该是重启了服务器) 需要加载刷新计时器
                undefined ->
                    ST = ?holiday_nian_gold_nian_appears,
                    GoldMonsterUpdateTime = date:parse_time(ST),
                    put(gold_monster_update_time, erlang:send_after(max(1, GoldMonsterUpdateTime - Now) * 1000, self(), gold_monster_update_time));
                _ ->
                    skip
            end;
        _ ->
            skip
    end,

    %%增加自增长定时器
    case get(add_val) of
        undefined ->
            put(add_val, erlang:send_after(?make_progress_check_cd * 1000, self(), add_val));
        _ ->
            skip
    end.


%%给排行榜增加排名
rank_dps(DpsList) ->
    DpsList1 = util:keys_sort([{asc, #role_monster_rank.unixtime}, #role_monster_rank.dps], DpsList),
    NewDpsList = do_rank_dps(DpsList1, 1, []),
    NewDpsList.
do_rank_dps([], _, DpsList) ->
    DpsList;
do_rank_dps([RoleRank = #role_monster_rank{}| Rest], Rank, DpsList) ->
    do_rank_dps(Rest, Rank + 1, [RoleRank#role_monster_rank{rank = Rank} | DpsList]);
do_rank_dps(_, _, DpsList) ->
    DpsList.

%%发放金色年兽排行榜奖励
gold_monster_rank_count([]) ->
    ok;
gold_monster_rank_count([#role_monster_rank{rank = Rank, r_id = Id} | Rest]) ->
    case holiday_nian_data:get_gold_monster_rank_reward(Rank) of
        RewardList when is_list(RewardList) ->
            mail:send(Id, {?T("金色年兽排名奖励"), color:msg(?T("尊敬的冒险者，您在金色年兽伤害排行榜中获得第~ts名的名次，获得下列的排名奖励！请再接再厉！ヾ（≧∇≦）〃"), [{green, Rank}]), items, RewardList, ?mail_holiday_nian});
        _ ->
            skip
    end,
    gold_monster_rank_count(Rest);
gold_monster_rank_count(_) ->
    ok.

%%获得新的红包比例
get_new_red_packet_radio(Now, OldRedPacketRadio) ->
    StartTime = date:unixtime({zero, Now - 86400}),
    EndTime = date:unixtime({zero, Now}),
    case db:get_one("select count(*) from role where (logout_time >= ? and logout_time <= ?) or (login_time >= ? and login_time <= ?) and lev >= ?", [StartTime, EndTime, StartTime, EndTime, 40], 60000) of
        {ok, Num} ->
            case holiday_nian_data:get_red_packet_radio2(Num) of
                NewRedPacketRadio when is_integer(NewRedPacketRadio) ->
                    NewRedPacketRadio;
                _ ->
                    OldRedPacketRadio
            end;
        _ ->
            OldRedPacketRadio
    end.

%%获得刷新的限时事件
%%get_filter_event_list([], FilterList) ->
%%    FilterList;
%%get_filter_event_list([GroupId | Rest], FilterList) ->
%%    case lists:keyfind(GroupId, 1, FilterList) of
%%        {GroupId, Num} ->
%%            NewFilterList = lists:keyreplace(GroupId, 1, FilterList, {GroupId, Num + 1}),
%%            get_filter_event_list(Rest, NewFilterList);
%%        _ ->
%%            get_filter_event_list(Rest, [{GroupId, 1} | FilterList])
%%    end.
