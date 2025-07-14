%%----------------------------------------------------
%%  
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_boss_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 活动boss活动界面数据
handle(25400, _Data, Role) ->
    holiday_boss:get_h_info(Role),
    ok;

%% 活动boss信息
handle(25401, {}, Role) ->
    holiday_boss:get_info(Role),
    ok;

%% 购买挑战次数
handle(25402, {}, Role) ->
    case holiday_boss:buy_count(Role) of
        {false, Msg, Count, BuyCount} ->
            {reply, {?false, Msg, Count, BuyCount}};
        {ok, NewRole, Count, BuyCount} ->
            {reply, {?true, ?T("购买成功"), Count, BuyCount}, NewRole}
    end;

%% 领取奖励
handle(25403, {}, Role) ->
    case holiday_boss:get_award(Role) of
        {false, Msg, AwardList} ->
            {reply, {?false, Msg, AwardList}};
        {ok, NewRole, AwardList} ->
            {reply, {?true, <<>>, AwardList}, NewRole}
    end;

%% 挑战活动boss
handle(25404, {}, Role) ->
    case holiday_boss:combat(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 获取新活动BOSS基础数据
handle(25410, _Data, Role) ->
    holiday_boss_new:push(Role),
    ok;

%% 购买挑战次数
handle(25411, {}, Role) ->
    case holiday_boss_new:buy_count(Role) of
        {false, Msg, Count, BuyCount} ->
            {reply, {?false, Msg, Count, BuyCount}};
        {ok, NewRole, Count, BuyCount} ->
            {reply, {?true, <<>>, Count, BuyCount}, NewRole}
    end;

%% 领取奖励
handle(25412, {}, Role) ->
    case holiday_boss_new:take_reward(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 挑战活动boss
handle(25413, {}, Role) ->
    case role_misc:check_cd(rpc_25413, 2000) of
        false ->
            {reply, {?false, ?T("操作过频繁")}};
        true ->
            case holiday_boss_new:combat(Role) of
                {false, Msg} ->
                    {reply, {?false, Msg}};
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole}
            end
    end;

%% 获取新活动BOSS基础数据
handle(25414, _Data, Role) ->
    holiday_boss_new:push_partner(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
