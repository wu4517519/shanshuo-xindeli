%%----------------------------------------------------
%% 合服目标
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_merge_goal_mgr).
-behaviour(gen_server).
-export([
    push/1
    ,get_reward/2
    ,login/1
    ,init/0
    ,get_lev_score/2
    ,gm_delete/1
    ,gm_delete_reward/1
    ,gm_delete_all/1
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("holiday.hrl").
-include("role.hrl").
-include("holiday_merge_goal.hrl").
-include("log.hrl").

%% @doc gm命令删掉全服积分
gm_delete(Role) ->
    {SysTemCampId, _Score, MaxScore} = sys_env:get(merge_goal, {0, 0, 0}),
    sys_env:save(merge_goal, {SysTemCampId, 0, MaxScore}),
    push(Role),
    ok.

%% @doc gm命令删除全部
gm_delete_all(Role) ->
    sys_env:save(merge_goal, {0, 0, 0}),
    sys_env:save(end_merge_goal, {0, 0, 0}),
    push(Role),
    ok.

%% @doc gm命令删掉已获得奖励
gm_delete_reward(Role = #role{m_holiday_merge_goal = MergeGoal}) ->
    NewMergeGoal = MergeGoal#m_merge_goal{reward = []},
    NewRole = Role#role{m_holiday_merge_goal = NewMergeGoal},
    push(NewRole),
    NewRole.

%% @doc 初始化
init() ->
    #m_merge_goal{}.

%% @doc 推送活动状态
-spec push(#role{}) -> ok.
push(Role = #role{m_holiday_merge_goal = #m_merge_goal{camp_id = CampId, reward = RewardList}}) ->
    {SysTemCampId, Score, MaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_3039_fun_merge_goal, ?hd_93039_fun_merge_goal, ?hd_993039_fun_merge_goal, ?hd_9993039_fun_merge_goal]) of
        #holiday{camp_id = CampId, end_time = EndTime} when SysTemCampId =:= CampId ->
            LastTime = max(0, EndTime - Now),
            {NowLev, NowScore, NowMaxScore} = get_lev_score(Score, MaxScore),
            holiday:push_bid_can_reward(Role, ?hd_9993039_fun_merge_goal),
            role:pack_send(27300, {LastTime, NowLev, NowScore, NowMaxScore, RewardList});
        _ ->
            role:pack_send(27300, {0, 0, 0, 0, []})
    end,
    ok.

%% @doc 领取奖励
-spec get_reward(list(), #role{}) -> {ok, #role{}} | {false, string()}.
get_reward(IdList, Role) ->
    case check_reward_cond(IdList, Role, []) of
        {ok, DataRewardList} ->
            Gain = format:val_to_gain(DataRewardList, holiday_merge_goal),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole = #role{m_holiday_merge_goal = MergeGoal = #m_merge_goal{reward = RewardList}}} ->
                    NewMergeGoal = MergeGoal#m_merge_goal{reward = IdList ++ RewardList},
                    NewRole = GainRole#role{m_holiday_merge_goal = NewMergeGoal},
                    push(NewRole),
                    holiday:push_bid_can_reward(NewRole, ?hd_9993039_fun_merge_goal),
                    log:log_gain(Gain, Role, NewRole, ?LS("合服目标奖励"), ?LS("领取奖励")),
                    {ok, NewRole};
                _ ->
                    {false, ?T("领取奖励失败")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("没有奖励")}
    end.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_merge_goal = MergeGoal = #m_merge_goal{camp_id = RoleCampId, reward = RewardList}}) ->
    {NowCampId, _Score, _MaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
    {EndCampId, EndScore, EndMaxScore} =  sys_env:get(end_merge_goal, {0, 0, 0}),
    %%先处理上一次活动 没领取奖励发邮件
    EndRole = #role{m_holiday_merge_goal = MergeGoal1} =
    case EndCampId =:= RoleCampId andalso RoleCampId > 0 of
        true ->
            MailRole = mail_reward(Role, RewardList, EndScore, EndMaxScore),
            EndMergeGoal = MergeGoal#m_merge_goal{camp_id = 0, reward = []},
            Role1 = MailRole#role{m_holiday_merge_goal = EndMergeGoal},
            Role1;
        _ ->
            Role
    end,
    %%再判断有没有新活动进来
    NewRole =
    case NowCampId > 0 of
        %%这一步是防止配表配了老数据的camp_id会被刷
        true when NowCampId =:= EndCampId  ->
            EndRole;
        true when NowCampId =:= RoleCampId ->
            EndRole;
        true ->
            NowMergeGoal = MergeGoal1#m_merge_goal{camp_id = NowCampId, reward = []},
            NowRole = EndRole#role{m_holiday_merge_goal = NowMergeGoal},
            NowRole;
        _ ->
            NowRole = EndRole#role{m_holiday_merge_goal = MergeGoal1#m_merge_goal{camp_id = 0, reward = []}},
            NowRole
    end,
    holiday:push_bid_can_reward(NewRole, ?hd_9993039_fun_merge_goal),
    {ok, NewRole}.

%% @doc 得到等级积分
-spec get_lev_score(pos_integer(), pos_integer()) -> {pos_integer(), pos_integer(), pos_integer()}.
get_lev_score(Score, MaxScore) ->
    ALLIntervalDataList = holiday_merge_goal_data:get_all_lev(),
    ALLIntervalDataList1 = lists:keysort(1, ALLIntervalDataList),
    do_get_lev_score(Score, MaxScore, ALLIntervalDataList1, 0).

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
    {CampId, Score, OldMaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
    case holiday_lib:get_open_holiday([?hd_3039_fun_merge_goal, ?hd_93039_fun_merge_goal, ?hd_993039_fun_merge_goal, ?hd_9993039_fun_merge_goal]) of
        #holiday{camp_id = CampId} ->
               skip;
        #holiday{camp_id = NewCampId, start_time = StartTime} when CampId > 0 ->
            BaseMaxScore = ?base_max_score,
            AliveNum = max(get_alive_num(), 1),
            Pro = get_pro(AliveNum) / 1000,
            RealMaxScore = round(BaseMaxScore * Pro),
            sys_env:save(end_merge_goal, {CampId, Score, OldMaxScore}),
            sys_env:save(merge_goal, {NewCampId, 0, RealMaxScore}),
            role_group:apply(world, {holiday_merge_goal_mgr, login, []}),
            interval(StartTime);
        #holiday{camp_id = NewCampId, start_time = StartTime} ->
            BaseMaxScore = ?base_max_score,
            AliveNum = max(get_alive_num(), 1),
            Pro = get_pro(AliveNum) / 1000,
            RealMaxScore = round(BaseMaxScore * Pro),
            sys_env:save(merge_goal, {NewCampId, 0, RealMaxScore}),
            role_group:apply(world, {holiday_merge_goal_mgr, login, []}),
            interval(StartTime);
        _ when CampId > 0 ->
            sys_env:save(end_merge_goal, {CampId, Score, OldMaxScore}),
            sys_env:save(merge_goal, {0, 0, 0}),
            role_group:apply(world, {holiday_merge_goal_mgr, login, []});
        _  ->
            sys_env:save(merge_goal, {0, 0, 0})
    end,
    {noreply, State};
%%加活动积分
do_handle_info({add_score, RolePid, Val}, State) ->
    {CampId, Score, OldMaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
    case holiday_lib:get_open_holiday([?hd_3039_fun_merge_goal, ?hd_93039_fun_merge_goal, ?hd_993039_fun_merge_goal, ?hd_9993039_fun_merge_goal]) of
        #holiday{camp_id = CampId} ->
            NewScore = min(Score + Val, OldMaxScore),
            sys_env:save(merge_goal, {CampId, NewScore, OldMaxScore}),
            role:apply(async, RolePid, {?MODULE, push, []});
        _ ->
            skip
    end,
    {noreply, State};
%%自增长
do_handle_info(interval, State) ->
    {CampId, Score, OldMaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
    case holiday_lib:get_open_holiday([?hd_3039_fun_merge_goal, ?hd_93039_fun_merge_goal, ?hd_993039_fun_merge_goal, ?hd_9993039_fun_merge_goal]) of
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

            ALLIntervalDataList = holiday_merge_goal_data:get_all_interval(),
            AllIntervalList = [DataInterval || {DataDay, DataInterval} <- ALLIntervalDataList, DataDay < RealDay],
            AllInterval = lists:sum(AllIntervalList),
            case holiday_merge_goal_data:get_interval(RealDay) of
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
                            sys_env:save(merge_goal, {CampId, NewScore, OldMaxScore}),
                            role_group:apply(world, {holiday_merge_goal_mgr, push, []})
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
    ProList = lists:keysort(2, holiday_merge_goal_data:score_pro_list()),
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

%%领取奖励时条件检查
check_reward_cond([], _, OldDataRewardList) ->
    {ok, OldDataRewardList};
check_reward_cond([Id | Rest], Role, OldDataRewardList) ->
    case check_reward_cond(Id, Role) of
        {ok, DataRewardList} ->
            check_reward_cond(Rest, Role, DataRewardList ++ OldDataRewardList);
        {false, Reason} ->
            {false, Reason}
    end;
check_reward_cond(_, _, _) ->
    {false, ?T("参数错误")}.
check_reward_cond(Id, #role{m_holiday_merge_goal = #m_merge_goal{camp_id = CampId, reward = RewardList}}) ->
    {SysTemCampId, Score, MaxScore} =  sys_env:get(merge_goal, {0, 0, 0}),
    case SysTemCampId =:= CampId andalso SysTemCampId > 0 of
        true ->
            Percent = Score / max(1, MaxScore) * 1000,
            case lists:member(Id, RewardList) of
                true ->
                    {false, ?T("你已经领取过该奖励了")};
                _ ->
                    case holiday_merge_goal_data:get_score_award(Id) of
                        {DataPercent, DataRewardList} when Percent >= DataPercent ->
                            {ok, DataRewardList};
                        _ ->
                            {false, ?T("当前不能领取该奖励")}
                    end
            end;
        _ ->
            {false, ?T("当前没有奖励可领取")}
    end.

%%自增长加定时器
interval(StartTime) ->
    Now = date:unixtime(),
    RealDay = util:uceil(max(0, Now - StartTime) / ?day_s(1)),
    case holiday_merge_goal_data:get_interval(RealDay) of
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

%%得到等级积分
do_get_lev_score(Score, MaxScore, IntervalList, OldAllPro) ->
    case IntervalList of
        [{Lev, Pro} | Rest] ->
            LevMaxScore = MaxScore * Pro / 1000,
            case Score > LevMaxScore of
                true ->
                    case Rest of
                        [] ->
                            {Lev, round(max(0, Score - MaxScore * OldAllPro / 1000)), round(MaxScore * max(0, (Pro - OldAllPro)) / 1000)};
                        _ ->
                            do_get_lev_score(Score, MaxScore, Rest, Pro)
                    end;
                _ ->
                    {Lev, round(max(0, Score - MaxScore * OldAllPro / 1000)), round(MaxScore * max(0, (Pro - OldAllPro)) / 1000)}
            end;
        _ ->
            {7, round(max(0, Score - MaxScore * 860 / 1000)), round(MaxScore * 140 / 1000)}
    end.

%%发邮件
mail_reward(Role, IdList, EndScore, EndMaxScore) ->
    ALLIntervalDataList = holiday_merge_goal_data:get_all_lev(),
    Pro = EndScore / EndMaxScore * 1000,
    case get_mail_reward(ALLIntervalDataList, Pro, IdList, []) of
        [] ->
            Role;
        RewardList when is_list(RewardList) ->
            {Assets, Items} = format:split_assets_items(RewardList),
            {ok, MailRole} = mail:add(Role, {?T("合服目标奖励补发"), ?T("亲爱的冒险者大人，这是您在合服目标中尚未领取的奖励，请查收"), Assets, Items, ?mail_merge_goal, ?day_s + date:unixtime()}),
            MailRole;
        _ ->
            Role
    end.

%%得到邮件奖励列表
get_mail_reward([], _, _, RewardList) ->
    RewardList;
get_mail_reward([{Lev, DataPro} | Rest], Pro, IdList, RewardList) ->
    case Pro >= DataPro of
        true ->
            case lists:member(Lev, IdList) of
                true ->
                    get_mail_reward(Rest, Pro, IdList, RewardList);
                _ ->
                    case holiday_merge_goal_data:get_score_award(Lev) of
                        {_, DataRewardList} ->
                            get_mail_reward(Rest, Pro, IdList, DataRewardList ++ RewardList);
                        _ ->
                            get_mail_reward(Rest, Pro, IdList, RewardList)
                    end
            end;
        _ ->
            get_mail_reward(Rest, Pro, IdList, RewardList)
    end;
get_mail_reward(_, _, _, RewardList) ->
    RewardList.
