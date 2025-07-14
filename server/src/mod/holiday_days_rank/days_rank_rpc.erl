%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 七天排行
%%% @end
%%% Created : 29 Jan 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(days_rank_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%%%% 进行中列表
%%handle(22700, {IsCluster}, _Role) ->
%%    List = days_rank_mgr:list(IsCluster),
%%    {reply, {IsCluster, List}};
%%
%%%% 排行榜信息
%%handle(22701, {Id}, Role) ->
%%    case days_rank_mgr:rank_info(Role, Id) of
%%        {ok, ET, Idx, Acc} ->
%%            {reply, {Id, ET, Idx, Acc}};
%%        _ -> ok
%%    end;
%%
%%%% 排行榜信息
%%handle(22703, {}, Role) ->
%%    days_rank:push_info(Role),
%%    ok;
%%
%%%% 排行榜信息
%%handle(22704, {Id}, Role) ->
%%    case days_rank:reward(Role, Id) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>, Id}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Id}}
%%    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
