%%----------------------------------------------------
%  个人推送礼包中央服管理进程
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(c_holiday_personal_gift_mgr).
-behaviour(gen_server).
-record(state, {}).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_personal_gift.hrl").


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
    %% 全服评分
    ets:new(personal_gift_score, [set, named_table, public, {keypos, 1}]),
    dets:open_file(personal_gift_score, [{file, "./dets/personal_gift_score.dets"}, {keypos, 1}]),
    dets:to_ets(personal_gift_score, personal_gift_score),
   
    State = #state{},
    
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({ref_center, WorldLev, VipLev, Type, Score}, State) ->  %% 刷新中央服标准分
    case ets:lookup(personal_gift_score, {WorldLev, VipLev, Type}) of
        [{_, {Type, LocalScore}} | _] when Score > LocalScore ->
            d_ets_lib:save_d_ets(personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
            big_world_lib:cast(all, holiday_personal_gift_mgr, info, [{WorldLev, VipLev, Type, Score}]);
        [] ->
            d_ets_lib:save_d_ets(personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
            big_world_lib:cast(all, holiday_personal_gift_mgr, info, [{WorldLev, VipLev, Type, Score}]);
        _ ->
            skip
    end,
    {noreply, State};
handle_info({sync_score_data, Pid, WorldLev}, State) ->  %% 同步游戏服数据
    VipList = vip_data:vip_list(),
    List = lookup(WorldLev, VipList, ?personal_score_all, []),
    Pid ! {save_score, List},
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

lookup(_WorldLev, [], _Type, List) ->
    List;
lookup(WorldLev, [VipLev | Other], Type, List) ->
    lookup(WorldLev, Other, Type, do_look_up(WorldLev, VipLev, Type, List)).

do_look_up(_WorldLev, _VipLev, [], List) ->
    List;
do_look_up(WorldLev, VipLev, [Type | Other], List) ->
    case ets:lookup(personal_gift_score, {WorldLev, VipLev, Type}) of
        [E | _] ->
            do_look_up(WorldLev, VipLev, Other, [E | List]);
        _ ->
            do_look_up(WorldLev, VipLev, Other, List)
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
