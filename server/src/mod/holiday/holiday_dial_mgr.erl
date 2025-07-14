%%----------------------------------------------------
%   %% 转盘管理进程
%%
%% @author liufenglin
%%----------------------------------------------------
-module(holiday_dial_mgr).
-behaviour(gen_server).
-export([
    update_ets/3
    ,get_award/1
    ,check/0
    ,get_log/0
    ,do_ref_award/0
   ]
).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
}).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("dial.hrl").

%% @doc 重置活动奖池奖励
do_ref_award() ->
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            LimitGold = holiday_dial_data:get_constant(min_reward),
            role_group:apply(world, {holiday_dial2, zero_flush, []}),
            update_ets(dial_pond, {CampId, LimitGold}, all)
    end.

%% @doc 获取奖池信息
get_award(HolidayId) ->
    case holiday_lib:get_open_holiday(HolidayId) of
        #holiday{camp_id = CampId} ->
            get_award_by_camp_id(CampId);
        _ ->
            0
    end.

%% @doc 通关camp_id获取数据
get_award_by_camp_id(CampId) ->
    case catch ets:lookup(dial_pond, CampId) of
        [{CampId, Num}|_] -> Num;
        _ ->
            0
    end.

%% @doc 获取日志信息
-spec get_log() -> list().
get_log() ->
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            get_log(CampId);
        _ ->
            []
    end.
get_log(CampId) ->
    case ets:lookup(holiday_dial_log, CampId) of
        [{CampId, Logs}] ->
            Logs;
        _ -> []
    end.

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% @doc 检查是否开启活动
check() ->
    info({check, ?holiday_dail}),
    info({check, ?hd_93035_func_predict}).

%% @doc IFNO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    %% 转盘管理进程
    dets:open_file(dial_pond, [{file, "./dets/dial_pond.dets"}, {keypos, 1}]),
    ets:new(dial_pond, [set, named_table, public, {keypos, 1}]),
    %% 转盘日志管理进程
    dets:open_file(holiday_dial_log, [{file, "./dets/holiday_dial_log.dets"}, {keypos, 1}]),
    ets:new(holiday_dial_log, [set, named_table, public, {keypos, 1}]),
%%    do_init(?holiday_dail),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, #state{}}.

do_init(HolidayId) when HolidayId =:= ?holiday_dail ->
    %% 判断国庆转盘活动是否开启了
    case holiday_lib:get_open_holiday(HolidayId) of
        #holiday{start_time = StartTime, end_time = EndTime, camp_id = CampId} ->
            Now = date:unixtime(),
            if
                Now>=EndTime ->
                    %% 活动已结束
                    ets:delete(dial_pond, CampId),
                    dets:delete(dial_pond, CampId);
                Now < StartTime ->
                    put(update_hour_zero, erlang:send_after((StartTime-Now) * 1000, self(), {check, HolidayId}));
                true ->
                    ets:from_dets(dial_pond, dial_pond),
                    LimitGold = holiday_dial_data:get_constant(min_reward),
                    role_group:apply(world, {holiday_dial2, zero_flush, []}),
                    case ets:lookup(dial_pond, CampId) of
                        {ok, [{CampId, Var}|_]} when Var>=LimitGold ->
                            skip;
                        _ ->
                            update_ets(dial_pond, {CampId, LimitGold}, all)
                    end
            end;
        _ ->
            skip
    end;
do_init(HolidayId) when HolidayId =:= ?hd_93035_func_predict ->
    %% 判断国庆转盘活动是否开启了
    case holiday_lib:get_open_holiday(HolidayId) of
        #holiday{} ->
            role_group:apply(world, {holiday_predict, zero_flush, []});
        _ ->
            skip
    end;
do_init(_HolidayId) ->
    skip.

%% 领取奖池奖励
handle_call({get_award, Num}, _From, State) ->
%%    Gold = get_award(?holiday_dail),
%%    AwardGold = trunc(Gold*Num/1000),
%%    update_ets(dial_pond, {?holiday_dail, max(3000, Gold-AwardGold)}, all),
    {Gold, AwardGold} =
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            GoldT = get_award_by_camp_id(CampId),
            AwardGoldT = trunc(GoldT*Num/1000),
            LimitGold = holiday_dial_data:get_constant(min_reward),
            update_ets(dial_pond, {CampId, max(LimitGold, GoldT-AwardGoldT)}, all),
            {GoldT, AwardGoldT};
        _ ->
            {0, 1}
    end,
    role_group:pack_send(world, 16676, {Gold}),
    {reply, {Gold, AwardGold}, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 挑战后刷新排行榜
handle_info({check, HolidayId}, State) ->
    do_init(HolidayId),
    {noreply, State};

%% 增加奖池奖励
handle_info({add, Num}, State) ->
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            Gold = get_award_by_camp_id(CampId),
            NewGold = Gold + Num,
            role_group:pack_send(world, 16676, {NewGold}),
            update_ets(dial_pond, {CampId, NewGold}, all);
        _ ->
            ok
    end,
    {noreply, State};

%% 增加全服日志
handle_info({add_log, AddLogs}, State) ->
    case holiday_lib:get_open_holiday(?holiday_dail) of
        #holiday{camp_id = CampId} ->
            Logs = get_log(CampId),
            NewLogs = lists:sublist(AddLogs ++ Logs, ?holiday_dial_max_log),
            ets:insert(holiday_dial_log, {CampId, NewLogs}),
            role_group:pack_send(world, 16674, {2, NewLogs});
        _ ->
            ok
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:insert(holiday_dial_log, ets:tab2list(holiday_dial_log)),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
