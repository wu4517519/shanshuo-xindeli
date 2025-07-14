%%----------------------------------------------------
%% 多轮自选不放回抽奖活动
%% @author wujinhan<947537249@qq.com>
%%-----------------------------------------------------
-module(holiday_optional_lottery_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 抽奖基础信息
handle(28300, {}, Role) ->
    holiday_optional_lottery:push_base_info(Role),
    ok;

%% 奖励信息
handle(28301, {}, Role) ->
    holiday_optional_lottery:push_award_info(Role),
    ok;

%% 抽奖
handle(28302, {Pos}, Role) ->
    case role_misc:check_cd(28302, 1000) of
        true ->
            case holiday_optional_lottery:lottery(Role, Pos) of
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg}}
            end;
        _ ->
            {reply, {?false, ?T("操作过于频繁，请稍等几秒钟")}}
    end;

%% 请求终极奖励可选列表
handle(28303, {}, Role) ->
    case holiday_optional_lottery:get_optional_list(Role) of
        {ok, OptionalList} ->
            {reply, {?true, <<>>, OptionalList}};
        {false, Msg} ->
            {reply, {?false, Msg, []}}
    end;

%% 选择终极奖励
handle(28305, {TypeId}, Role) ->
    case holiday_optional_lottery:choose_option(Role, TypeId) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求红点
handle(28306, {}, Role) ->
    holiday_optional_lottery:push_point(Role),
    ok;

%% 点击图标
handle(28307, {}, Role) ->
    case holiday_optional_lottery:click_ico(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 跳转到下一轮
handle(28308, {}, Role) ->
    case holiday_optional_lottery:next_round(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
