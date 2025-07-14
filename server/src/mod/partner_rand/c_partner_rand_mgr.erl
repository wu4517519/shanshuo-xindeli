%%----------------------------------------------------
%% 英雄随机池中央服管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_partner_rand_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([print_num/1]).
-export([
    match_tab/1
    ,tab/1
]).
-record(state, {next_num = 1}).
-include("common.hrl").
-include("partner_rand.hrl").

print_num(tab) ->
    [?P("~w => ~w~n", [tab(Id), ets:info(tab(Id), size)]) || Id <- lists:seq(1,20)],
    ok;
print_num(tab2) ->
    [?P("~w => ~w~n", [tab(Id), dets:info(tab(Id), size)]) || Id <- lists:seq(1,20)],
    ok;
print_num(match_tab) ->
    [?P("~w => ~w~n", [match_tab(Id), ets:info(match_tab(Id), size)]) || Id <- lists:seq(1, 5)],
    ok.

%% 更新ets/dets信息
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).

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
    %% 1,用于统计{bid, 星级}内的伙伴总数 主键为{bid, star}
    d_ets_lib:new_ets(c_partner_rand_num, 1, set),
    %% 总数据量预期为9*50*150 不到10万
    %% 2,产生10个ets来保存匹配数据
    open_match_ets(5),
    %% 3,产生10个ets来保存匹配数据
    open_ets(20),

    NextNum = sys_env:get(c_partner_rand_mgr, 1),
    State = #state{next_num = NextNum},

    ResetTime = sys_env:get(c_partner_rand_reset_time, 0),

    %% 每周日重置随机库数据
    util:set_timer(c_partner_rand_reset_time, max(0, ResetTime - date:unixtime()), c_partner_rand_reset_time),

    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 启动精英赛ets
open_match_ets(0) -> ok;
open_match_ets(N) ->
    TabName = match_tab(N),
    ets:new(TabName, [set, named_table, public, {keypos, #partner_rand_match.id}]),
    open_match_ets(N - 1).

%% 启动精英赛ets
open_ets(0) -> ok;
open_ets(N) ->
    TabName = tab(N),
    dets:open_file(TabName, [{file, lists:concat(["./dets/c_partner_rand_", N, ".dets"])}, {keypos, #partner_rand.id}, {type, set}]),
    ets:new(TabName, [set, named_table, public, {keypos, #partner_rand.id}]),
    Fun =
        fun(Data) ->
            NewData = #partner_rand{id = Id, bid = Bid, star = Star, power = Power} = do_ver(Data),
            update_ets(TabName, NewData, ets),
            update_ets(match_tab(Id), to_match_data(NewData), ets),
            {PowerType, _MaxNum} = partner_rand_lib:get_power_type(Power, Star),
            OldNum = get_num({Bid, Star, PowerType}),
            NewNum = OldNum + 1,
            update_ets(c_partner_rand_num, {{Bid, Star, PowerType}, NewNum}, ets),
            continue
        end,
    dets:traverse(TabName, Fun),
    open_ets(N - 1).


do_ver(Data = #partner_rand{ver = ?PARTNER_RAND_VEER}) ->
    Data.
to_match_data(#partner_rand{id = Id, bid = Bid, role_id = RoleId, lev = Lev, star = Star, power = Power}) ->
    #partner_rand_match{id = Id, bid = Bid, role_id = RoleId, lev = Lev, star = Star, power = Power}.

%% DETS
tab(1) -> c_partner_rand_1;
tab(2) -> c_partner_rand_2;
tab(3) -> c_partner_rand_3;
tab(4) -> c_partner_rand_4;
tab(5) -> c_partner_rand_5;
tab(6) -> c_partner_rand_6;
tab(7) -> c_partner_rand_7;
tab(8) -> c_partner_rand_8;
tab(9) -> c_partner_rand_9;
tab(10) -> c_partner_rand_10;
tab(11) -> c_partner_rand_11;
tab(12) -> c_partner_rand_12;
tab(13) -> c_partner_rand_13;
tab(14) -> c_partner_rand_14;
tab(15) -> c_partner_rand_15;
tab(16) -> c_partner_rand_16;
tab(17) -> c_partner_rand_17;
tab(18) -> c_partner_rand_18;
tab(19) -> c_partner_rand_19;
tab(20) -> c_partner_rand_20;
tab(N) when N > 20 -> tab(N rem 20 + 1).
%% DETS
match_tab(1) -> c_partner_rand_match_1;
match_tab(2) -> c_partner_rand_match_2;
match_tab(3) -> c_partner_rand_match_3;
match_tab(4) -> c_partner_rand_match_4;
match_tab(5) -> c_partner_rand_match_5;
%%match_tab(6) -> c_partner_rand_match_6;
%%match_tab(7) -> c_partner_rand_match_7;
%%match_tab(8) -> c_partner_rand_match_8;
%%match_tab(9) -> c_partner_rand_match_9;
%%match_tab(10) -> c_partner_rand_match_10;
%%match_tab(11) -> c_partner_rand_match_11;
%%match_tab(12) -> c_partner_rand_match_12;
%%match_tab(13) -> c_partner_rand_match_13;
%%match_tab(14) -> c_partner_rand_match_14;
%%match_tab(15) -> c_partner_rand_match_15;
%%match_tab(16) -> c_partner_rand_match_16;
%%match_tab(17) -> c_partner_rand_match_17;
%%match_tab(18) -> c_partner_rand_match_18;
%%match_tab(19) -> c_partner_rand_match_19;
%%match_tab(20) -> c_partner_rand_match_20;
match_tab(N) when N > 5 -> match_tab(N rem 5 + 1).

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
%% 收到游戏服同步数据
do_handle_info({sync_data, FromPid}, State) ->
    FromPid ! {sync_status_to_zone, ets:tab2list(c_partner_rand_num)},
    {noreply, State};
%% 收到上报的数据
do_handle_info({push_partner, PushL}, State = #state{next_num = NextNum}) ->
    NewNextNum = do_update_data(PushL, NextNum),
    DoDelNum = NewNextNum - NextNum,
    case get(need_del_ids) of
        L = [_|_] ->
            {DelIds, OtherIds} = list_util:split(DoDelNum, L),
            [{ets:delete(match_tab(Id), Id), ets:delete(tab(Id), Id)} || Id <- DelIds],
            put(need_del_ids, OtherIds);
        _ ->
            skip
    end,
    sys_env:save(c_partner_rand_mgr, NewNextNum),
    {noreply, State#state{next_num = NewNextNum}};

do_handle_info({del_partner, N}, State) when N < 21 ->
    EtsTab = tab(N),
    Fun = fun(#partner_rand{id = Id, eqms = Eqm}, Acc) ->
          case length(Eqm) < 4 of 
              true -> [Id | Acc];
              _ -> Acc 
          end
    end,
    Ids = ets:foldl(Fun, [], EtsTab),
    put(del_partner_ids, Ids),
    ?INFO("del_partner==~w  ~w", [N, length(Ids)]),
    util:set_ms_timer(del_partner_timer, 100, {do_del_partner, N}),
    {noreply, State};
do_handle_info({do_del_partner, N}, State) ->
    case erase(del_partner_ids) of 
        [Id | T] ->
            case ets:lookup(tab(N), Id) of 
                [#partner_rand{bid = Bid, star = Star, power = Power}] ->
                    {PowerType, MaxNum} = partner_rand_lib:get_power_type(Power, Star),
                    OldNum = get_num({Bid, Star, PowerType}),
                    NewNum = max(OldNum -1, 0),
                    ets:delete(match_tab(N), Id),
                    ets:delete(tab(N), Id),
                    dets:delete(tab(N), Id),
                    update_ets(c_partner_rand_num, {{Bid, Star, PowerType}, NewNum}, ets),
                    cluster_lib:cast(all, partner_rand_mgr, info, [{update_max_num, {Bid, Star, PowerType, MaxNum}}]);
                _ -> skip 
            end,
            util:set_ms_timer(del_partner_timer, 500, {do_del_partner, N}),
            put(del_partner_ids, T);
        _ ->
            util:set_ms_timer(del_partner_timer, 100, {del_partner, N + 1}) 
    end,
    {noreply, State};

%% 重置数据
do_handle_info(c_partner_rand_reset_time, State) ->
    ?INFO("中央服重置了英雄池数据"),
    %% 1:删除dets数据
    List = lists:seq(1,20),
    [dets:delete_all_objects(tab(Num)) || Num <- List],
    %% 2：统计旧数据id （用于每次上报时删除对应数量的旧数据）
    Fun1 = fun(#partner_rand_match{id = Id}, Acc) ->
        [Id | Acc]
    end,
    Fun = fun(Num, Acc) ->
        EtsTab = match_tab(Num),
        Ids = ets:foldl(Fun1, [], EtsTab),
        Ids ++ Acc
    end,
    NeedDelIds = lists:foldl(Fun, [], lists:seq(1,5)),
    put(need_del_ids, NeedDelIds),
    %% 3：清空c_partner_rand_num，并广播给所有服，让玩家可以上报数据
    ets:delete_all_objects(c_partner_rand_num),
    catch cluster_lib:cast(all, partner_rand_mgr, info, [c_partner_rand_do_rester]),
    %% 4：重新设置超时时间
    Now = date:unixtime(),
    TimeOut = date:week_next_diff([6], {7, 0, 1}),
    ResetTime = Now + TimeOut + util:rand(1, 1800),
    sys_env:save(c_partner_rand_reset_time, ResetTime),
    util:set_timer(c_partner_rand_reset_time, max(0, ResetTime - Now), c_partner_rand_reset_time),
    {noreply, State};

do_handle_info(_Info, State) ->
    {noreply, State}.

do_update_data([], NextNum) -> NextNum;
do_update_data([DataT = #partner_rand{bid = Bid, star = Star, power = Power} | PushL], NextNum) ->
    {PowerType, MaxNum} = partner_rand_lib:get_power_type(Power, Star),
    OldNum = get_num({Bid, Star, PowerType}),
    case get_num({Bid, Star, PowerType}) of
        OldNum when OldNum > MaxNum -> do_update_data(PushL, NextNum);
        OldNum ->
            Data = DataT#partner_rand{id = NextNum},
            NewNum = OldNum + 1,
            update_ets(c_partner_rand_num, {{Bid, Star, PowerType}, NewNum}, ets),
            case NewNum >= MaxNum of
                true ->
                    cluster_lib:cast(all, partner_rand_mgr, info, [{update_max_num, {Bid, Star, PowerType, MaxNum}}]);
                _ ->
                    skip
            end,
            update_ets(tab(NextNum), Data, all),
            update_ets(match_tab(NextNum), to_match_data(Data), ets),
            do_update_data(PushL, NextNum + 1)
    end.

get_num({Bid, Star, PowerType}) ->
    case ets:lookup(c_partner_rand_num, {Bid, Star, PowerType}) of
        [{_, OldNum}]  -> OldNum;
        _ -> 0
    end.
