%%----------------------------------------------------
%% 英雄随机池匹配进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_rand_match_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, info/2, cast/1, call/1, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    do_open_match_pro/0
    ,do_match/1
    ,tab/1
]).
-record(state, {}).
-include("common.hrl").
-include("partner_rand.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("role.hrl").
-include("planes.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

do_open_match_pro() ->
    do_open_match_pro(20).

%% 启动精英赛匹配进程
do_open_match_pro(0) -> ok;
do_open_match_pro(N) ->
    partner_rand_match_mgr:start_link(N),
    do_open_match_pro(N - 1).

%% 匹配进程名
tab(1) -> partner_rand_match_1;
tab(2) -> partner_rand_match_2;
tab(3) -> partner_rand_match_3;
tab(4) -> partner_rand_match_4;
tab(5) -> partner_rand_match_5;
tab(6) -> partner_rand_match_6;
tab(7) -> partner_rand_match_7;
tab(8) -> partner_rand_match_8;
tab(9) -> partner_rand_match_9;
tab(10) -> partner_rand_match_10;
tab(11) -> partner_rand_match_11;
tab(12) -> partner_rand_match_12;
tab(13) -> partner_rand_match_13;
tab(14) -> partner_rand_match_14;
tab(15) -> partner_rand_match_15;
tab(16) -> partner_rand_match_16;
tab(17) -> partner_rand_match_17;
tab(18) -> partner_rand_match_18;
tab(19) -> partner_rand_match_19;
tab(20) -> partner_rand_match_20;
tab(N) when N > 20 -> tab(N rem 20 + 1).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc Info信息请求
info({Rid, _}, Info) ->
    info(Rid, Info);
info(Rid, Info) ->
    LoaclName = tab(Rid),
    ?DEBUG("===进程~w=====信息:~w", [LoaclName, Info]),
    LoaclName ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link(Num) ->
    LocalName = list_to_atom(lists:concat(["partner_rand_match_", Num])),
    gen_server:start_link({local, LocalName}, ?MODULE, [], []).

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
%% 处理匹配
do_handle_info({match, RolePid, RoleId, MatchPower, PosTypes, BidProRios, Args, {M, F, A}}, State) ->
    case big_world_lib:is_link() of
        true ->
            big_world_lib:cast(center, ?MODULE, do_match, [{RolePid, RoleId, MatchPower, 1, 1, [], PosTypes, BidProRios, Args, M, F, A}]);
        _ ->
            case cluster_lib:is_link() of
                true ->
                    cluster_lib:cast(center, ?MODULE, do_match, [{RolePid, RoleId, MatchPower, 1, 1, [], PosTypes, BidProRios, Args, M, F, A}]);
                _ ->
                    ?DEBUG("未连接中央服", []),
                    role_lib:cast(by_pid, RolePid, {M, F, [[], A]})
            end
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

do_match(Info) ->
    TabLists = [c_partner_rand_mgr:match_tab(TabId) || TabId <- util:shuffle(lists:seq(1, 5))],
    do_match_(Info, TabLists).
do_match_({RolePid, {Rid, Sid}, _MatchPower, _Round, Pos, MatchPartners, _PosTypes, _BidProRios, _Args, M, F, A}, _TabLists) when Pos > 4 ->
    PushPartners = convert_load_partner(MatchPartners, []),
    ?INFO("{~w:~s}匹配了~w个对手", [Rid, Sid, {_MatchPower, length(PushPartners), MatchPartners}]),
    role_lib:cast(by_pid, RolePid, {M, F, [PushPartners, A]});
do_match_({RolePid, RoleId, MatchPower, Round, Pos, MatchPartners, PosTypes, ExitBids, Args, M, F, A}, TabLists) ->
    ?DEBUG("匹配了~w个对手", [{Pos, Round, length(MatchPartners)}]),
    PowerRios = planes_data:get_macth_limit_match_power(MatchPower),
    case lists:keyfind(Round, 1, PowerRios) of
        false ->
            ?DEBUG("匹配了~w个对手", [{Pos, Round, length(MatchPartners)}]),
            do_match_({RolePid, RoleId, MatchPower, 1, Pos + 1, MatchPartners, PosTypes, ExitBids, Args, M, F, A}, TabLists);
        {_, MinPowerRio, MaxPowerRio} ->
%%            {_, MinPowerRio, MaxPowerRio} = list_util:keyfind(Round, 1, PowerRios, {Round, -1000, 1000000}),
%%            LimitMinMatchPower = trunc((1000 + MinPowerRio) * MatchPower * 0.001),
%%            LimitMaxMatchPower = trunc((1000 + MaxPowerRio) * 0.001 * max(MatchPower, 1)),
            LimitMinMatchPower = trunc(MinPowerRio * MatchPower * 0.001),
            LimitMaxMatchPower = trunc(MaxPowerRio * 0.001 * MatchPower),
            PosBid1 = case lists:keyfind(1, 1, MatchPartners) of
                          {_, _, BidTemp} -> BidTemp;
                          _ -> 0
                      end,
            PosBid2 = case lists:keyfind(2, 1, MatchPartners) of
                          {_, _, BidTemp2} -> BidTemp2;
                          _ -> 0
                      end,
            PosBid3 = case lists:keyfind(3, 1, MatchPartners) of
                          {_, _, BidTemp3} -> BidTemp3;
                          _ -> 0
                      end,
            DoFun = ets:fun2ms(fun(#partner_rand_match{id = IdT, bid = Bid, power = MatchPowerT, role_id = RoleIdT})
                when MatchPowerT =< LimitMaxMatchPower
                andalso MatchPowerT >= LimitMinMatchPower
                andalso Bid =/= PosBid1
                andalso Bid =/= PosBid2
                andalso Bid =/= PosBid3
                andalso RoleIdT =/= RoleId
                -> {IdT, Bid}
            end),
            Group = list_util:keyfind(Pos, PosTypes, 1),
            GroupId  = maps:get(group_id, Args, 1),
            RandList = planes_data:get_match_group_rand_list({GroupId, Group}),
            L = get_match_roles(DoFun, TabLists, ExitBids, MatchPartners, RandList, []),
            case length(L) >= 30 of
                true ->
                    RandList2 = calc_pro(Pos, RandList, L, []),
                    {Id, Bid, _} = util:rand_list(RandList2, 3),
                    ?DEBUG("匹配了~w个对手", [{Pos, Round, length(MatchPartners)}]),
                    do_match_({RolePid, RoleId, MatchPower, 1, Pos + 1, [{Pos, Id, Bid} | MatchPartners], PosTypes, ExitBids, Args, M, F, A}, TabLists);
                false when Round == length(PowerRios) andalso length(L) > 0 ->
                    RandList2 = calc_pro(Pos, RandList, L, []),
                    {Id, Bid, _} = util:rand_list(RandList2, 3),
                    ?DEBUG("匹配了~w个对手", [{Pos, Round, length(MatchPartners)}]),
                    do_match_({RolePid, RoleId, MatchPower, 1, Pos + 1, [{Pos, Id, Bid} | MatchPartners], PosTypes, ExitBids, Args, M, F, A}, TabLists);
                _ ->
                    ?DEBUG("匹配了~w个对手", [{Pos, Round, length(MatchPartners)}]),
                    do_match_({RolePid, RoleId, MatchPower, Round + 1, Pos, MatchPartners, PosTypes, ExitBids, Args, M, F, A}, TabLists)
            end
    end.
get_match_roles(_DoFun, [], _ExitBids, _MatchPartners, _RandList, MatchList) -> MatchList;
get_match_roles(DoFun, [TabName | TabLists], ExitBids, MatchPartners, RandList, MatchList) ->
    case ets:select(TabName, DoFun, 60) of
        {L, _} ->
            L1 = [{IdT, Bid} || {IdT, Bid} <- L, lists:keymember(Bid, 1, RandList) andalso (not lists:keymember(Bid, 1, ExitBids)) andalso (not lists:keymember(Bid, 3, MatchPartners)) andalso (not lists:keymember(IdT, 1, MatchList))],
            NewMatchList = MatchList ++ L1,
            case length(NewMatchList) >= 40 of 
                true -> 
                    NewMatchList;
                _ ->
                    get_match_roles(DoFun, TabLists, ExitBids, MatchPartners, RandList, NewMatchList) 
            end;
        _ ->
            get_match_roles(DoFun, TabLists, ExitBids, MatchPartners, RandList, MatchList)
    end.

%% 计算权重
calc_pro(_Pos, _RandList, [], ProList) -> ProList;
calc_pro(Pos, RandList, [{Id, Bid} | L], ProList) ->
    Pro = list_util:keyfind(Bid, RandList, 0),
    calc_pro(Pos, RandList, L, [{Id, Bid, Pro} | ProList]).

%%转换record
convert_load_partner([], Lists) -> Lists;
convert_load_partner([{Pos, Id, Bid} | Other], Lists) ->
    case convert_load_partner(Pos, Id, Bid) of
        false -> convert_load_partner(Other, Lists);
        Data ->
            convert_load_partner(Other, [Data | Lists])
    end;
convert_load_partner(Pos, #partner_rand{bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, use_skin = UseSkin, all_attr = AllAttr, skills = Skills, break_skills = BreakSkills,
    set_skills = SetSkills, eqms = Eqm, artifacts = Artifacts, holy_eqm = HolyEqm, end_time = EndTime, dower_skill = DowerSkill, power = Power}) ->
    #planes_load_partner{pos = Pos, bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, use_skin = UseSkin, all_attr = AllAttr, skills = Skills, break_skills = BreakSkills,
        set_skills = SetSkills, eqms = Eqm, artifacts = Artifacts, holy_eqm = HolyEqm, end_time = EndTime, dower_skill = DowerSkill, power = Power}.
convert_load_partner(Pos, Id, Bid) ->
    case ets:lookup(c_partner_rand_mgr:tab(Id), Id) of
        [Data = #partner_rand{} | _] ->
            convert_load_partner(Pos, Data);
        _ ->
            case ets:lookup(c_partner_rand_mgr:tab(Bid), Id) of
                [Data = #partner_rand{} | _] ->
                    convert_load_partner(Pos, Data);
                _ ->
                    false
            end
    end.
