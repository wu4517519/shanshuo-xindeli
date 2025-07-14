%%----------------------------------------------------
%% 神界冒险管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(adventure_mgr).
-behaviour(gen_server).
-export([calc_time/0]).
-export([async_exec/3]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("adventure.hrl").
-include("formation.hrl").
-include("rank.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-include("mail.hrl").

%% 计算阶段开始结束时间
calc_time() ->
    OpenTime = 1563724800,  %% 开启矿战后，以2019/7/22号的时间作为起始点，全服统一时间
    Now = date:unixtime(),
    StartTime = 
    case Now > OpenTime of 
        true ->
            OpenTime + ((Now - OpenTime) div (?day_s(2))) * ?day_s(2);
        _ ->
            OpenTime 
    end,
    {StartTime, StartTime + ?day_s(2)}.

%% @doc 异步管理进程操作处理
-spec async_exec(atom(), atom(), list) -> ok.
async_exec(Mod, Fun, Args) ->
    cast({async, Mod, Fun, Args}).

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
    {_StartTime, EndTime} = calc_time(),
    util:set_timer(season_timer, EndTime - date:unixtime(), season),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 异常操作处理
handle_cast({async, Fun, Mod, Args}, State) ->
    try
        apply(Fun, Mod, Args)
    catch
        X:T -> ?ERR("exec_fun:~w,~w, error:~w,~w", [Fun, Mod, X, T])
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 赛季处理
handle_info(season, State) ->
    ?INFO("赛季结算处理", []),
    {_StartTime, EndTime} = calc_time(),
    util:set_timer(season_timer, EndTime - date:unixtime(), season),
    rank_mgr:info({clear, ?rank_adventure}),
    {{_Y, _Month, Day}, {_Hour, _Minu, _}} = date:seconds_to_datetime(EndTime),
    mail:global_send(#gmail{id = {adventure,Day}, end_time = EndTime, subject = ?T("神界冒险可探索"), content = ?T("亲爱的冒险者大人，神界冒险玩法可进行探索，请从主城-秘境探险中进入！"), conds = [{minlev,adventure_data:get_const(open_lev)}, {is_adventure, 0}]}),
    %% adventure_mine_mgr:info(reward),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
