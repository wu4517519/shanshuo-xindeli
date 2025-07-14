%%----------------------------------------------------
%  个人推送礼包中央服管理进程
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_personal_gift_mgr).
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
    ets:new(local_personal_gift_score, [set, named_table, public, {keypos, 1}]),
    dets:open_file(local_personal_gift_score, [{file, "./dets/local_personal_gift_score.dets"}, {keypos, 1}]),
    dets:to_ets(local_personal_gift_score, local_personal_gift_score),
    
    %%  从中央服请求数据
    erlang:send_after(600000 + util:rand(1, 1200000), self(), sync_score_data),
    State = #state{},
    
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({WorldLev, VipLev, Type, Score}, State) ->
    d_ets_lib:save_d_ets(local_personal_gift_score, {{WorldLev, VipLev, Type}, {Type, Score}}),
    {noreply, State};
handle_info(sync_score_data, State) ->
    WorldLev = world_lev:get_world_lev(),
    big_world_lib:cast(center, c_holiday_personal_gift_mgr, info, [{sync_score_data, self(), WorldLev}]),
    {noreply, State};
handle_info({save_score, List}, State) ->
    d_ets_lib:save_d_ets(local_personal_gift_score, List),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
