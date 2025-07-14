%%%-------------------------------------------------------------------
%%% @author liwl <loptimus2510@gmail.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 剧情动作处理
%%% @end
%%% Created : 10 Mar 2017 by liwl <loptimus2510@gmail.com>
%%%-------------------------------------------------------------------
-module(drama_act).

%% API
-export([
         do/2
         , act_to_type/1
         , get_act_play_list/0
         , reset_act_play_list/0
         , is_show_main/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("pos.hrl").
-include("drama.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("unit.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% 获取本次剧情播报列表信息
get_act_play_list() ->
    case get(drama_act_play_list) of
        L = [_ | _] -> lists:reverse(L);
        _ -> []
    end.

%% 向剧情播报列表增加项
add_act_play(Play = #drama_play{label = Label}) ->
    put(drama_act_play_list, [Play#drama_play{act_type = act_to_type(Label)} | get(drama_act_play_list)]).

%% 重置剧情播报列表
reset_act_play_list() ->
    put(drama_act_play_list, []).

%% @doc 执行动作
do([], Role) ->
    Role;
do([H | Rest], Role) ->
    do(Rest, do(H, Role));

%% 创建剧情单位
do({Label = create_obj, BaseId, MapBid, X, Y, Dir}, Role = #role{m_drama = MDrama = #m_drama{obj_list = ObjList}}) ->
    Obj = #drama_obj{base_id = BaseId, map_bid = MapBid, x = X, y = Y, dir = Dir},
    add_act_play(#drama_play{label = Label, base_id = BaseId, map_bid = MapBid, x = X, y = Y, val = Dir}),
    NewObjL = lists:keystore(BaseId, #drama_obj.base_id, ObjList, Obj),
    NewMDrama = MDrama#m_drama{obj_list = NewObjL},
    Role#role{m_drama = NewMDrama};

%% 删除剧情单位
do({Label = remove_obj, BaseId}, Role = #role{m_drama = MDrama = #m_drama{obj_list = ObjList}}) ->
    add_act_play(#drama_play{label = Label, base_id = BaseId}),
    Role#role{m_drama = MDrama#m_drama{obj_list = lists:keydelete(BaseId, #drama_obj.base_id, ObjList)}};

%% 进入战斗
do({kill_mon, MonBid}, Role = #role{}) ->
    {_, PosInfo} = formation_lib:query_formation_info(Role, ?COMBAT_TYPE_CHAPTER, 0),
    NRole = Role#role{is_auto = ?false},
    case combat_lib:start_mon_combat(NRole, ?COMBAT_TYPE_DRAMA, PosInfo, MonBid) of
        {ok, _Pid} ->
            NRole;
        Err ->
            ?ERR("剧情进入战斗异常[MonBid:~w][Err:~w]",[MonBid, Err]),
            Role
    end;

do({kill_mon, MonBid, AddFighters}, Role = #role{lev = Lev}) ->
    AtkGroup = add_partner_fighter(AddFighters, Role, []),
    %% NewAtkGroup = add_main_fighter(AtkGroup, Role),
    {ok, #unit{id = UnitId, pid = UnitPid, base_id = BaseId}} = unit_convert:to(unit, MonBid),
    DefGroup = unit_monster:gen_fight_objects(Lev, MonBid),
    CombatMap = unit_data:get_combat_map(MonBid),
    Args = #{ext_args => [{unit, {UnitId, UnitPid, BaseId}}], combat_map => CombatMap},
    PosInfo = [#formation_pos{id = 0, pos = Pos} || #fight_object{pos = Pos} <- AtkGroup],
    NRole = Role#role{is_auto = ?false},
    case combat_lib:start_combat(NRole, ?COMBAT_TYPE_DRAMA, AtkGroup, DefGroup, PosInfo, Args) of
        {ok, _Pid} ->
            NRole;
        Err ->
            ?ERR("剧情进入战斗异常[MonBid:~w][Err:~w]",[MonBid, Err]),
            Role
    end;

%% 容错
do(_Unknow, Role) ->
    %% ?ERR("[~ts]未知的剧情动作:~w", [Role#role.name, Unknow]),
    Role.

%% @doc 动作转换成类型
-spec act_to_type(Label :: atom()) -> non_neg_integer().
act_to_type(create_obj) -> 1;                   % 创建剧情单位
act_to_type(remove_obj) -> 2;                   % 删除剧情单位
act_to_type(Label) ->
    ?ERR("非法剧情动作类型[Label:~w]", [Label]),
    0.

%% @doc 剧情中是否显示主城（通常只有登录时触发剧情时才会调用到）
is_show_main(DramaBid) ->
    case drama_data:get(DramaBid) of
        #drama_data{act = [Act]} ->             % 判断该单步动作是否为服务端优先处理，若为优先处理，则不显示主城；否则，显示主城
            not is_srv_prior_act(Act);
        _ ->
            true
    end.

%% @doc 是否为服务端优先处理的单步动作
is_srv_prior_act({kill_mon, _MonBid}) -> true;
is_srv_prior_act({kill_mon, _MonBid, _AddFighters}) -> true;
is_srv_prior_act(_) -> false.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 添加剧情伙伴参战者
add_partner_fighter([], _Role, Acc) ->
    Acc;
add_partner_fighter([H | Rest], Role, Acc) ->
    case add_partner_fighter(H, Role) of
        {ok, FighterObj} ->
            add_partner_fighter(Rest, Role, [FighterObj | Acc]);
        _ ->
            add_partner_fighter(Rest, Role, Acc)
    end.

add_partner_fighter({BaseId, Pos}, Role) ->
    add_partner_fighter({BaseId, Pos, 0, 0}, Role);
add_partner_fighter({BaseId, Pos, Star}, Role) ->
    add_partner_fighter({BaseId, Pos, Star, 0}, Role);
add_partner_fighter({BaseId, Pos, Star, Lev}, Role) ->
    case partner_data:get_base(BaseId) of
        Data = #partner_base_data{} ->
            Partner = partner:init_partner(Role, Data, 0, Star, Lev),
            FighterObj = partner:gen_fight_object(Role, Partner, combat_lib:is_leader(Pos)),
            {ok, FighterObj#fight_object{pos = Pos}};
        _ ->
            ?ERR("[~ts]添加未知的剧情伙伴[BaseId:~w]参战者", [Role#role.name, BaseId]),
            false
    end.
