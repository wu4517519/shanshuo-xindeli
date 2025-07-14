%%----------------------------------------------------
%% 幸运锦鲤活动处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lucky_dog_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_info/1
]).
-record(state, {}).
-include("common.hrl").
-include("holiday_lucky_dog.hrl").
-include("holiday.hrl").

%% @doc 获取锦鲤信息
-spec get_info(pos_integer()) -> {pos_integer(), list()}.
get_info(CampId) ->
    case ets:lookup(holiday_lucky_dog_info, CampId) of
        [#holiday_lucky_dog_info{period = Period, lucky_dog = Lists, status = Status} | _] -> {Period, Status, Lists};
        _ ->
            info(do_init_holiday),
            {1, 0, []}
    end.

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

    %% 幸运锦鲤数据
    dets:open_file(holiday_lucky_dog_info, [{file, "./dets/holiday_lucky_dog_info.dets"}, {keypos, #holiday_lucky_dog_info.camp_id}]),
    ets:new(holiday_lucky_dog_info, [set, named_table, public, {keypos, #holiday_lucky_dog_info.camp_id}]),
    ets:from_dets(holiday_lucky_dog_info, holiday_lucky_dog_info),

    util:set_ms_timer(do_open, date:next_diff({23,50,0}) * 1000, do_open),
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
    ?INFO("执行关闭"),
    dets:insert(holiday_lucky_dog_info, ets:tab2list(holiday_lucky_dog_info)),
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

%% 23点50开奖
do_handle_info(do_open, State) ->
    util:set_ms_timer(do_open, date:next_diff({23,50,0}) * 1000, do_open),
    case holiday_lib:get_open_holiday([?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId, start_time = StartTime} ->
            Period = date:day_diff(StartTime, date:unixtime()) + 1,
            List = [Number || {_,_, _, _, _, _, Number, _} <- holiday_lucky_dog_data:get_award_info({CampId, Period}), Number =/= 0],
            case ets:lookup(holiday_lucky_dog_info, CampId) of
                [Info = #holiday_lucky_dog_info{} | _] -> %% 23点50开奖后要设置成新的天数周期
                    NewInfo = Info#holiday_lucky_dog_info{period = Period, status = 1},
                    ets:insert(holiday_lucky_dog_info, NewInfo),
                    dets:insert(holiday_lucky_dog_info, NewInfo);
                _ ->
                    NewInfo = #holiday_lucky_dog_info{camp_id = CampId, period = Period, status = 1},
                    ets:insert(holiday_lucky_dog_info, NewInfo),
                    dets:insert(holiday_lucky_dog_info, NewInfo)
            end,
            notice:broadcast(rumor_left_top, color:msg(?T("幸运锦鲤开奖啦！本期锦鲤奖尾号是~ts、~ts、~ts，幸运儿快来领奖吧！"), [{red, lists:nth(1, List)}, {red, lists:nth(2, List)}, {red, lists:nth(3, List)}])),
            role_group:apply(world, {holiday_lucky_dog_lib, info, []}),     %% 全服推送开奖
            {noreply, State};
        _ ->
            {noreply, State}
    end;

%% 0点更新
do_handle_info(zero, State) ->
    case holiday_lib:get_open_holiday([?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId, start_time = StartTime} ->
            ?INFO("锦鲤活动执行0点更新", []),
            Period = date:day_diff(StartTime, date:unixtime()) + 1,
            case ets:lookup(holiday_lucky_dog_info, CampId) of
                [#holiday_lucky_dog_info{period = Period, status = 0} | _] -> skip;
                [Info = #holiday_lucky_dog_info{} | _] ->
                    NewInfo = Info#holiday_lucky_dog_info{period = Period, status = 0},
                    ets:insert(holiday_lucky_dog_info, NewInfo),
                    dets:insert(holiday_lucky_dog_info, NewInfo);
                _ ->
                    NewInfo = #holiday_lucky_dog_info{camp_id = CampId, period = Period},
                    ets:insert(holiday_lucky_dog_info, NewInfo),
                    dets:insert(holiday_lucky_dog_info, NewInfo)
            end,
            {noreply, State};
        _ ->
            {noreply, State}
    end;

%% 执行活动初始化
do_handle_info(do_init_holiday, State) ->
    case holiday_lib:get_open_holiday([?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId, start_time = StartTime} ->
            case ets:lookup(holiday_lucky_dog_info, CampId) of
                [#holiday_lucky_dog_info{} | _] -> skip;
                _ ->
                    Period = date:day_diff(StartTime, date:unixtime()) + 1,
                    NewInfo = #holiday_lucky_dog_info{camp_id = CampId, period = Period},
                    ets:insert(holiday_lucky_dog_info, NewInfo),
                    dets:insert(holiday_lucky_dog_info, NewInfo)
            end,
            util:set_ms_timer(do_open, date:next_diff({23,50,0}) * 1000, do_open),
            {noreply, State};
        _ ->
            {noreply, State}
    end;

%% 计算中奖情况
do_handle_info({calc_num, RoleId, Period, QuestId, Lev, AccRmb}, State) ->
    case holiday_lib:get_open_holiday([?hd_3046_func_holiday_dog, ?hd_93046_func_holiday_dog, ?hd_993046_func_holiday_dog]) of
        #holiday{camp_id = CampId} ->
            {Num, LuckyType} = calc_num(CampId, Period, Lev, AccRmb),
            role_lib:cast(by_id, RoleId, {holiday_lucky_dog_lib, apply_calc_num, [{calc_num, Period, QuestId, Num, LuckyType}]}),
            {noreply, State};
        _ ->
            {noreply, State}
    end;
do_handle_info(_Info, State) ->
    {noreply, State}.

% 计算中奖号码
calc_num(CampId, Period, Lev, AccRmb) ->
    AawardInfo = holiday_lucky_dog_data:get_award_info({CampId, Period}),
    {LuckyType, LimitNumber} = calc_lucky_type(AawardInfo, CampId, Period, Lev, AccRmb),
    LimitNoNumber = [LimitNumberT || {_LuckyTypeT, _LimitNum, _MinLev, _MaxLev, _LimitCharge, _MustCounts, LimitNumberT, _Pro} <- AawardInfo],
    {do_calc_num(LimitNumber, LimitNoNumber), LuckyType}.
do_calc_num(0, LimitNoNumber) ->
    Num1 = util:rand(1000, 9999),
    AllRandNum = lists:seq(1000, 9999),
    Fun = fun(Num, Acc) ->
        case Num >= 1000 of
            true ->
                [Num | Acc];
            _ ->
%%                Acc ++ [T*1000 + Num || T <- lists:seq(1, 9)]
                Acc ++ [T || T <- AllRandNum, (T rem 10 == Num) orelse (T rem 100 == Num) orelse (T rem 1000 == Num)]
        end
    end,
    NoNumber = lists:foldl(Fun, [], LimitNoNumber),
    Num2 = [T || T <- lists:seq(1000,9999), not lists:member(T, NoNumber)],
    Num1 * 10000 + util:rand_list(Num2);
do_calc_num(LimitNumber, _LimitNoNumber) when LimitNumber >= 10000 ->
    Num1 = util:rand(100, 999),
    Num1 * 100000 + LimitNumber;
do_calc_num(LimitNumber, _LimitNoNumber) when LimitNumber >= 1000 andalso LimitNumber < 10000 ->
    Num1 = util:rand(1000, 9999),
    Num1 * 10000 + LimitNumber;
do_calc_num(LimitNumber, _LimitNoNumber) when LimitNumber >= 100 ->
    Num1 = util:rand(10000, 99990),
    Num1 * 1000 + LimitNumber;
do_calc_num(LimitNumber, _LimitNoNumber) when LimitNumber >= 10 ->
    Num1 = util:rand(100000, 999900),
    Num1 * 100 + LimitNumber;
do_calc_num(LimitNumber, _LimitNoNumber) ->
    Num1 = util:rand(1000000, 9999000),
    Num1 * 10 + LimitNumber.


calc_lucky_type([], _CampId, _Period, _Lev, _AccRmb) -> {4, 0};
calc_lucky_type([{LuckyType, LimitNum, MinLev, MaxLev, LimitCharge, MustCounts, LimitNumber, Pro} | AawardInfo], CampId, Period, Lev, AccRmb) ->
    case Lev >= MinLev andalso MinLev =< MaxLev andalso AccRmb >= LimitCharge of
        true ->
            case is_must(CampId, Period, LuckyType, LimitNum, MustCounts) of
                {true, Info} ->
                    do_add_count(Info, {Period, LuckyType}, 0, 1),
                    {LuckyType, LimitNumber};
                {false, limit_num, Info}->
                    calc_lucky_type(AawardInfo, CampId, Period, Lev, AccRmb);
                {false, Info} ->
                    case util:rand_per_mille(Pro) of
                        true ->
                            do_add_count(Info, {Period, LuckyType}, 0, 1),
                            {LuckyType, LimitNumber};
                        _ ->
                            calc_lucky_type(AawardInfo, CampId, Period, Lev, AccRmb)
                    end;
                _ ->
                    calc_lucky_type(AawardInfo, CampId, Period, Lev, AccRmb)
            end;
        _ ->
            calc_lucky_type(AawardInfo, CampId, Period, Lev, AccRmb)
    end.
is_must(CampId, Period, LuckyType, LimitNum, MustCounts) ->
    case ets:lookup(holiday_lucky_dog_info, CampId) of
        [Info = #holiday_lucky_dog_info{lucky_dog = LuckyDog} | _] ->
            Maps = list_util:keyfind({Period, LuckyType}, LuckyDog, #{}),
            DoCount = maps:get(do_count, Maps, 0),
            MustCount = maps:get(must_count, Maps, 0),
            do_add_count(Info, {Period, LuckyType}, 1, 0),
            case (DoCount + 1) >= LimitNum andalso LimitNum > 0 of
                true -> {false, limit_num, Info};
                _ ->
                    {lists:member(MustCount, MustCounts), Info}
            end;
        _ ->
            ?ERR("新春锦鲤在计算号码时，找不到活动数据:~w", [CampId]),
            error
    end.
do_add_count(Info = #holiday_lucky_dog_info{lucky_dog = LuckyDog}, {Period, LuckyType}, AddMustCount, AddDoCount) ->
    Maps = list_util:keyfind({Period, LuckyType}, LuckyDog, #{}),
    DoCount = maps:get(do_count, Maps, 0),
    MustCount = maps:get(must_count, Maps, 0),
    NewDoCount = DoCount + AddDoCount,
    NewMustCount = MustCount + AddMustCount,
    NewMaps = Maps#{do_count => NewDoCount, must_count => NewMustCount},
    NewInfo = Info#holiday_lucky_dog_info{lucky_dog = lists:keystore({Period, LuckyType}, 1, LuckyDog, {{Period, LuckyType}, NewMaps})},
    ets:insert(holiday_lucky_dog_info, NewInfo).