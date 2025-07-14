%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 战力礼包
%%% @end
%%% Created : 20 June 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(guild_skill_rpc).

-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 公会技能信息
handle(23700, {Career}, Role) ->
    case guild_skill:info(Role, Career) of
        {ok, Info} ->
            {reply, {Info}};
        _ ->
            {ok}
    end;

%% 激活指定职业的公会技能
handle(23701, {Id}, Role) ->
    case guild_skill:activate(Role, Id) of
        {ok, NewRole, Opt} ->
            Career = maps:get(career, Opt, 0),
            {reply, {?true, ?T("激活成功"), Career, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0}}
    end;

%% 更新分组Id
handle(23702, {Career, Id}, _Role) ->
    {reply, {Career, Id}};

%% 公会技能概要信息（用于辅助客户端显示红点）
handle(23703, {}, Role) ->
    {ok, Outline} = guild_skill:outline(Role),
    {reply, {Outline}};

%% 返还公会技能
handle(23704, {Career}, Role) ->
    {IsFirst, LossGold, ReturnGain} = guild_skill:calc_return_loss(Role, Career),
    {reply, {IsFirst, LossGold, ReturnGain}};

%% 返还
handle(23705, {Career}, Role) ->
    case guild_skill:return_guild_skill(Role, Career) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Career}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Career}}
    end;

%% 突破
handle(23706, {Type}, Role) ->
    case guild_skill:break(Role, Type) of
        {ok, NewRole} ->
            {reply, {?true, ?T("突破成功"), Type}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Type}}
    end;

%% 升级突破后的属性等级
handle(23707, {Type, Id}, Role) ->
    case guild_skill:lev_break_attr(Role, Type, Id) of
        {ok, NewRole} ->
            {reply, {?true, ?T("升级成功"), Type}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Type}}
    end;

%% 升级突破后的技能等级
handle(23708, {Type}, Role) ->
    case guild_skill:lev_break_skill(Role, Type) of
        {ok, NewRole} ->
            {reply, {?true, ?T("升级成功"), Type}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Type}}
    end;

%%重置突破后的属性和技能
handle(23709, {Type}, Role) ->
    case guild_skill:reset_break_type(Role, Type) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Type}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Type}}
    end;

%%查看突破后该类型的信息
handle(23710, {Type}, Role) ->
    guild_skill:push(Role, 23710, Type),
    ok;

%%查看突破后该类型的信息
handle(23711, {}, Role) ->
    guild_skill:push(Role, 23711),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("[~ts]收到无效的RPC调用[Cmd:~w][Data:~w]", [_Role#role.name, _Cmd, _Data]),
    {error, unknow_command}.
