%%----------------------------------------------------
%% 情人节大作战管理进程
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_valentines_mgr).
-behaviour(gen_server).
-export([
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([gm_add_score/2]).
-record(state, {}).
-include("common.hrl").
-include("holiday.hrl").
-include("role.hrl").
-include("holiday_valentines.hrl").
-include("log.hrl").
-include("rank.hrl").

%% @doc gm命令加全服积分
gm_add_score(_Role, AddScore) ->
    {SysTemCampId, Score, MaxScore} = sys_env:get(valentines_score, {0, 0, 0}),
    sys_env:save(valentines_score, {SysTemCampId, Score + AddScore, MaxScore}),
    role_group:apply(world, {holiday_valentines, push_base_info, []}),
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

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%%重载活动时检测活动
do_handle_info(check_status, State) ->
    {CampId, Score, OldMaxScore} =  sys_env:get(valentines_score, {0, 0, 0}),
    case holiday_lib:get_open_holiday([?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{camp_id = CampId, start_time = StartTime} ->
            interval(StartTime),
            ok;
        #holiday{camp_id = NewCampId, start_time = StartTime} when CampId > 0 ->
            BaseMaxScore = ?val_base_max_score,
            AliveNum = max(get_alive_num(), 1),
            Pro = get_pro(AliveNum) / 1000,
            RealMaxScore = round(BaseMaxScore * Pro),
            sys_env:save(end_valentines_score, {CampId, Score, OldMaxScore}),
            sys_env:save(valentines_score, {NewCampId, 0, RealMaxScore}),
            rank_award(),   %% 排行结算
            role_group:apply(world, {holiday_valentines, login, []}),
            interval(StartTime);
        #holiday{camp_id = NewCampId, start_time = StartTime} ->
            BaseMaxScore = ?val_base_max_score,
            AliveNum = max(get_alive_num(), 1),
            Pro = get_pro(AliveNum) / 1000,
            RealMaxScore = round(BaseMaxScore * Pro),
            sys_env:save(valentines_score, {NewCampId, 0, RealMaxScore}),
            role_group:apply(world, {holiday_valentines, login, []}),
            interval(StartTime);
        _ when CampId > 0 ->
            sys_env:save(end_valentines_score, {CampId, Score, OldMaxScore}),
            sys_env:save(valentines_score, {0, 0, 0}),
            rank_award(),   %% 排行结算
            role_group:apply(world, {holiday_valentines, login, []});
        _  ->
            sys_env:save(valentines_score, {0, 0, 0})
    end,
    {noreply, State};
%%加活动积分
do_handle_info({add_score, RolePid, Val}, State) ->
    {CampId, Score, OldMaxScore} =  sys_env:get(valentines_score, {0, 0, 0}),
    case holiday_lib:get_open_holiday([?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{camp_id = CampId} ->
            NewScore = min(Score + Val, OldMaxScore),
            sys_env:save(valentines_score, {CampId, NewScore, OldMaxScore}),
            role:apply(async, RolePid, {holiday_valentines, push_base_info, []});
        _ ->
            skip
    end,
    {noreply, State};
%%自增长
do_handle_info(interval, State) ->
    {CampId, Score, OldMaxScore} =  sys_env:get(valentines_score, {0, 0, 0}),
    case holiday_lib:get_open_holiday([?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines]) of
        #holiday{camp_id = CampId, start_time = StartTime} ->
            Now = date:unixtime(),
            %%今天已过的小时
            TodayHour = util:floor(max(0, Now - StartTime) / ?hour_s) rem 24,
            %%今天已过的秒数
            TodayUnixtime = max(0, Now - StartTime) rem ?day_s,
            %%活动的周期天数
            RealDay = util:uceil(max(0, Now - StartTime) / ?day_s(1)),
            %%现在玩家的总积分比例
            NowPro = Score / max(1, OldMaxScore) * 1000,

            ALLIntervalDataList = holiday_valentines_data:get_all_interval(),
            AllIntervalList = [DataInterval || {DataDay, DataInterval} <- ALLIntervalDataList, DataDay < RealDay],
            AllInterval = lists:sum(AllIntervalList),
            case holiday_valentines_data:get_interval(RealDay) of
                {DataPro, Interval, TotalTime} when TodayHour < TotalTime ->
                    AllProTime = TotalTime * ?hour_s / max(1, Interval),
                    TodayProTime = TodayUnixtime / max(1, Interval),
                    TodayPro = DataPro / AllProTime * TodayProTime,
                    %%该时间最小的积分比例
                    MinPro = TodayPro + AllInterval,
                    case NowPro >= MinPro of
                        true ->
                            skip;
                        _ ->
                            NewScore = min(round(OldMaxScore * MinPro / 1000), OldMaxScore),
                            sys_env:save(valentines_score, {CampId, NewScore, OldMaxScore}),
                            role_group:apply(world, {holiday_valentines, push_base_info, []})
                    end;
                _ ->
                    skip
            end,
            interval(StartTime);
        _ ->
            skip
    end,
    {noreply, State};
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

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% 排行结算
rank_award() ->
    #rank{list = L} = rank_mgr:lookup(?rank_hd_valentines),
    log_rank:save(?rank_hd_valentines),
    rank_mgr:clear([?rank_hd_valentines]),
    Fun = fun(#rank_rc{id = RoleId, idx = Rank}) ->
        case holiday_valentines_data:rank_reward(Rank) of
            Award = [_ | _] ->
                {MailAssets, MailItems} = format:split_assets_items(Award),
                Content = color:msg(?T("亲爱的冒险者大人：\n恭喜您在甜蜜大作战活动中获得了情人节个人积分排行榜第~ts名的好名次。附件是活动的排行奖励，请注意查收"), [{red, Rank}]),
                Mail = {?T("甜蜜大作战积分排行榜结算"), Content, MailAssets, MailItems,  ?LS("甜蜜大作战积分排行榜结算")},
                mail:send(RoleId, Mail);
            _ ->
                ok
        end
    end,
    lists:map(Fun, L),
    ok.

%% 获取过去一天本服的在线人数
get_alive_num() ->
    LimitDay = 1,
    LimitTime = date:unixtime() - ?day_s(LimitDay),
    case db:get_one("select count(*) from role where logout_time > ? or login_time > ?", [LimitTime, LimitTime], 60000) of
        {ok, Num} -> Num;
        _ -> 0
    end.

%% 获取本服系数
get_pro(AliveNum) ->
    ProList = lists:keysort(2, holiday_valentines_data:score_pro_list()),
    do_get_pro(ProList, AliveNum).

do_get_pro([], _AliveNum) ->
    800;
do_get_pro([{_, Min, Max, Pro} | Rest], AliveNum) ->
    case AliveNum >= Min andalso AliveNum =< Max of
        true ->
            Pro;
        _ ->
            do_get_pro(Rest, AliveNum)
    end.

%%自增长加定时器
interval(StartTime) ->
    Now = date:unixtime(),
    RealDay = util:uceil(max(0, Now - StartTime) / ?day_s(1)),
    case holiday_valentines_data:get_interval(RealDay) of
        {_DataPro, Interval, _TotalTime} ->
            Ref = erlang:send_after(Interval * 1000, self(), interval),
            case get(interval) of
                OldRef when is_reference(OldRef) -> erlang:cancel_timer(OldRef);
                _ ->
                    skip
            end,
            put(interval, Ref);
        _ ->
            skip
    end.

