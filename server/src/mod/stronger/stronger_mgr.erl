%%----------------------------------------------------
%% 全服最强英雄管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(stronger_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    check_first_partner/1
    ,get_stronger_score/1
]).
-record(state, {}).
-include("common.hrl").
-include("partner.hrl").

%% @doc 获取最强伙评分
-spec get_stronger_score(pos_integer()) -> list().
get_stronger_score(Bid) ->
    case ets:lookup(stronger_partner, Bid) of
        [{_, List}|_] ->
            List;
        _ ->
            []
    end.

%% @doc 判断英雄是否是最强英雄
-spec check_first_partner(#partner{}) -> ok.
check_first_partner(#partner{bid = Bid, score_lists = ScoreList}) ->
    Score1 = lists:sum([T || {_, T} <- ScoreList]),
    List = get_stronger_score(Bid),
    Score2 = lists:sum([T2 || {_, T2} <- List]),
    case Score1 > Score2 of
        true ->
            ets:insert(stronger_partner, {Bid, ScoreList}),
            dets:insert(stronger_partner, {Bid, ScoreList});
        _ ->
            ok
    end.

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
    %% 最强英雄数据
    dets:open_file(stronger_partner, [{file, "./dets/stronger_partner.dets"}, {keypos, 1}]),
    ets:new(stronger_partner, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(stronger_partner, stronger_partner),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
