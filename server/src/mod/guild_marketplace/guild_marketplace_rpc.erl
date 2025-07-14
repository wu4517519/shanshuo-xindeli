%%----------------------------------------------------
%%  公会宝库
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_marketplace_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("package.hrl").
-include("guild.hrl").

handle(_, _, #role{guild_bag = #guild_bag{id = {0, <<>>}}}) ->
    ok;

%%宝库信息
handle(26900, {}, Role) ->
    guild_marketplace_lib:push(26900, Role),
    ok;

%%出售商品
handle(26901, {Id, Num, Storage}, Role) when Num > 0 andalso (Storage =:= ?package_type_bag orelse Storage =:= ?package_type_eqm)->
    role:send_buff_begin(),
    case guild_marketplace_lib:sell_market(Id, Num, Storage, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("出售商品失败")}}
    end;

%%购买商品
handle(26902, {Id, Num}, Role) when Num > 0 ->
    role:send_buff_begin(),
    case guild_marketplace_lib:buy_market(Id, Num, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("购买商品失败")}}
    end;

%%公告信息
handle(26903, {}, Role) ->
    guild_marketplace_lib:push(26903, Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
