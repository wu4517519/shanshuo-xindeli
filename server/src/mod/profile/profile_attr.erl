%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 个人设置属性
%%% @end
%%% Created :  4 Nov 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(profile_attr).

%% API
-export([
         calc/2
        ,attr_list/1
        ,update/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("attr.hrl").
-include("avatar.hrl").
-include("say.hrl").
-include("honor.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 个性设置属性Kv列表
-spec attr_list(#role{}) -> [{AttrId :: integer(), AttVal :: integer()}].
attr_list(Role) ->
    calc(Role, #attr{}).
%%    Attr = calc(Role, #attr{}),
%%    Lists = attr_data:attr2atom_kv(Attr),
%%    [{attr_data:attr_atom2id(Key), Val} || {Key, Val} <- Lists, Val > 0].

%% @doc 计算模块属性
-spec calc(RoleOrRobot, Attr) -> NewAttr when
        RoleOrRobot :: #role{} | #role_robot{},
        Attr :: #attr{}, NewAttr :: #attr{}.
calc(RoleOrRobot, Attr) ->
    calc([avatar, say_frame, honor, looks], RoleOrRobot, Attr, []).

calc([], #role{name = _Name}, _BaseAttr, Attr) ->
    Attr;
calc([], #role_robot{name = _Name}, _BaseAttr, Attr) ->
    Attr;
calc([Label | Rest], RoleOrRobot, BaseAttr, Attr) ->
    ModAttr = mod_attr(Label, RoleOrRobot),
    calc(Rest, RoleOrRobot, BaseAttr, item_lib:merge(Attr, ModAttr)).
%%calc([Label | Rest], RoleOrRobot, BaseAttr, Attr) ->
%%    ModAttr = mod_attr(Label, RoleOrRobot),
%%    Attr2 = attr_calc:calc_by_base_attr(BaseAttr, ModAttr),
%%    NewAttr = attr_data:mix_attr_and_attr(Attr, Attr2),
%%    calc(Rest, RoleOrRobot, BaseAttr, NewAttr).

%% @doc 更新属性
-spec update(#role{}) -> #role{}.
update(Role) ->
    partner_lib:ref_partner_by_type(Role, [0], []).

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 获取模块属性
mod_attr(avatar, #role{m_avatar = #m_avatar{frames = Frames}}) ->
    frames_attr(Frames, []);
mod_attr(say_frame, #role{m_say = #m_say{frames = Frames}}) ->
    frames_attr(Frames, []);
mod_attr(honor, #role{m_honor = #m_honor{list = List}}) ->
    frames_attr(List, []);
mod_attr(do_open, #role{m_honor = #m_honor{list = List}}) ->
    frames_attr(List, []);
mod_attr(avatar, #role_robot{avatar_frames = Frames}) ->
    frames_attr(Frames, []);
mod_attr(say_frame, #role_robot{say_frames = Frames}) ->
    frames_attr(Frames, []);
mod_attr(looks, Role) ->
    role_looks:attr(Role);
mod_attr(_Label, _Role) ->
    [].

%% @doc 个性设置属性
frames_attr([], Acc) ->
    Acc;
frames_attr([H | Rest], Acc) ->
    AttrCfg = frames_attr(H),
    NewAcc = AttrCfg ++ Acc,
    frames_attr(Rest, NewAcc).

frames_attr(#avatar_frame{base_id = BaseId}) ->
    case avatar_data:get(BaseId) of
        #avatar_frame_data{attr = Attr} ->
            Attr;
        _ ->
            ?ERR("不存在的头像框:~w", [BaseId]),
            []
    end;
frames_attr(#say_frame{base_id = BaseId}) ->
    case say_data:get(BaseId) of
        #say_frame_data{attr = Attr} ->
            Attr;
        _ ->
            ?ERR("不存在的聊天框:~w", [BaseId]),
            []
    end;
frames_attr(#honor{base_id = BaseId}) ->
    case honor_data:get(BaseId) of
        #honor_data{attr = Attr} ->
            Attr;
        _ ->
            ?ERR("不存在的称号:~w", [BaseId]),
            []
    end;
frames_attr(Unknow) ->
    ?ERR("未知的个性设置属性:~w", [Unknow]),
    [].
