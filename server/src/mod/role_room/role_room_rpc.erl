%%----------------------------------------------------
%%  角色个人空间
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_room_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").

%% 设置城市信息
handle(25800, {CityId}, Role) ->
    case role_room:set_city(Role,CityId) of
        {false, Reason} ->
            {reply, {?false, Reason, CityId}};
        {ok, NRole} ->
            {sync, {?true, ?T("设置成功"), CityId}, NRole}
    end;

%% 关注/取消关注
handle(25801, {Rid, Sid}, Role) ->
    case role_room:set_fanse(Role, {Rid, Sid}) of
        {false, Reason, Flag} ->
            {reply, {?false, Reason, Flag}};
        {ok, NRole, Flag} ->
            {reply, {?true, <<>>, Flag}, NRole}
    end;

%% 获取排行数据
handle(25802, {}, Role) ->
    {MyRank, RankList} = role_room:get_ranks(Role),
    {reply, {MyRank, RankList}};

%% 设置徽章使用
handle(25805, {Pos, Id}, Role) ->
    case role_room_honor:set_honor(Role, Pos, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Pos, Id}};
        {ok, NRole} ->
            {sync, {?true, ?T("设置成功"), Pos, Id}, NRole}
    end;

%% 请求所有徽章
handle(25806, {Rid, Sid}, Role) ->
    {Point, AllList, UseList} = role_room_honor:get_honor(Role, {Rid, Sid}),
    {reply, {Point, AllList, UseList}};

%% 成就信息
handle(25810, {}, Role = #role{}) ->
    room_feat:push_info(Role),
    ok;

%% 领取成就奖励
handle(25812, {Id}, Role = #role{}) ->
    Now = date:unixtime(),
    case room_feat:reward(Role, [Id]) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id, Now}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id, Now}}
    end;

%% 点击了指定隐藏成就
handle(25813, {Id}, Role = #role{}) ->
    NRole = room_feat:close_limit_feat(Role, Id),
    {ok, NRole};

%% 请求指定隐藏成就要不要弹窗
handle(25814, _Data, Role) ->
    room_feat:is_close_limit_feat(Role),
    ok;

%% 英雄分享
handle(25815, {Id, Channel}, Role) ->
    case room_feat_share:badges_share(Role, Id, Channel) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, ?T("")}}
    end;

%% 查看分享的英雄信息
handle(25816, {Id, SrvId}, _Role) ->
    room_feat_share:look_badges_share(SrvId, Id),
    ok;

%% 成就分享
handle(25817, {Id, Channel}, Role) ->
    case room_feat_share:feat_share(Role, Id, Channel) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, ?T("")}}
    end;

%% 查看分享的成就信息
handle(25818, {Id, SrvId}, _Role) ->
    room_feat_share:look_feat_share(SrvId, Id),
    ok;

%% 英雄分享
handle(25819, {Channel}, Role) ->
    case room_feat_share:honor_share(Role, Channel) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            NRole = role_trigger:fire(#evt_honor_share{}, Role),
            {reply, {?true, ?T("")}, NRole}
    end;

%% 查看分享的英雄信息
handle(25820, {Id, SrvId}, _Role) ->
    room_feat_share:look_honor_share(SrvId, Id),
    ok;

%% 查看成长之路信息
handle(25830, {Start, Num}, Role) ->
    room_grow:get_info(Role, Start, Num),
    ok;

%% 成长之路分享
handle(25831, {Channel}, Role) ->
    case room_feat_share:grow_share(Role, Channel) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            NRole = role_trigger:fire(#evt_grow_share{}, Role),
            {reply, {?true, ?T("")}, NRole}
    end;

%% 查看分享的成长之路信息
handle(25832, {RId, SrvId, Start, Num}, Role) ->
    room_feat_share:look_grow_share(Role, {RId, SrvId}, Start, Num),
    ok;

%% 成长之路嘉年华数据
handle(25833, {}, Role) ->
    room_grow:get_carnival_data(Role),
    ok;

%% 留言板留言
handle(25835, {RId, SrvId, Data}, Role) ->
    case room_bbs:leave_message(Role, {RId, SrvId}, Data) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, ?T("留言成功")}, NRole}
    end;

%% 留言板留言回复
handle(25836, {RId, SrvId, ToBbsId, Data}, Role) ->
    case room_bbs:back_message(Role, {RId, SrvId}, ToBbsId, Data) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, ?T("回复成功")}, NRole}
    end;

%% 获取留言板留言信息
handle(25837, {RId, SrvId, Start, Num}, Role) ->
    room_bbs:get_message(Role, {RId, SrvId}, Start, Num),
    ok;

%% 删除留言板信息
handle(25838, {BbsId}, Role) ->
    NRole = room_bbs:del_message(Role, BbsId),
    {reply, {?true, ?T("删除成功"), BbsId}, NRole};

%% 设置留言板回复权限
handle(25839, {Type}, Role) ->
    NRole = room_bbs:set_bbs_info(Role, Type),
    {reply, {?true, ?T("设置成功"), Type}, NRole};

%% 设置留言板回复权限
handle(25840, {RId, SrvId, BbsId}, Role) ->
    NRole = room_bbs:read_message(Role, {RId, SrvId}, BbsId),
    {ok, NRole};

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
