%%----------------------------------------------------
%%  个人推送礼包
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_personal_gift_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 基础信息
handle(26300, {}, Role) ->
    holiday_personal_gift:push_base_info(Role),
    ok;

%% 是否有弹窗
handle(26301, {}, Role) ->
    case holiday_personal_gift:is_pop(Role) of
        {ok, NewRole, true} ->
            {reply, {?true}, NewRole};
        _ ->
            {reply, {?false}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
