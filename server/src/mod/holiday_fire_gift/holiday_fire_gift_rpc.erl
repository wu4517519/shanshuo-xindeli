%%----------------------------------------------------
%% 成长自选商城
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_fire_gift_rpc).
-export([
    handle/3
]).
-include("common.hrl").
-include("role.hrl").

%% 礼包信息展示
handle(27800, {}, Role) ->
    {NRole, InfoList} = holiday_fire_gift:get_info(Role),
    {reply, {InfoList}, NRole};

%% 0元礼包购买
handle(27801, {PackageId}, Role) ->
    case holiday_fire_gift:buy_zero(Role, PackageId) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.