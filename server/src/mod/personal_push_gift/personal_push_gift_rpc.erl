%%----------------------------------------------------
%% 个推仓检礼包
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(personal_push_gift_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 基础信息
handle(28900, {}, Role) ->
    personal_push_gift:push_base_info(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
