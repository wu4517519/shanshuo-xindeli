%%----------------------------------------------------
%% 任务剧情处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(drama_quest).

-export([
         login/1
         , create_task_unit/3
         , remove_task_unit/2
         , click_obj/3
         , create_extra_unit/3
         , remove_extra_unit/2
         , send_drama_obj_act/2
        ]).

-include("common.hrl").
-include("role.hrl").
-include("drama.hrl").
-include("quest.hrl").
-include("unit.hrl").
-include("trigger.hrl").

%% @doc 上线处理
-spec login(#role{}) -> #role{}.
login(Role) ->
    reset_quest(Role).

%% @doc 建立任务怪
create_task_unit(Role, QuestId, Progress) ->
    create_task_unit(Role, QuestId, Progress, []).
create_task_unit(Role, QuestId, Progs, Args) ->
    case do_create_task_unit(Progs, Role, QuestId, Args, []) of
        {ok, NRole, []} ->
            NRole;
        {ok, NRole, PlayObjs} ->
            send_drama_obj_act(NRole, PlayObjs),
            NRole
    end.

%% @doc 通知客户端创建剧情单位
send_drama_obj_act(_Role, []) ->
    ok;
send_drama_obj_act(Role, PlayObjs) ->
    ActType = drama_act:act_to_type(create_obj),
    Plays = [#drama_play{act_type = ActType, type = Type, base_id = BaseId, map_bid = MapBid, x = X, y = Y, val = Dir} ||
                #drama_obj{type = Type, base_id = BaseId, map_bid = MapBid, x = X, y = Y, dir = Dir} <- PlayObjs
            ],
    role:pack_send(Role, 11110, {0, Plays}).

do_create_task_unit([], Role, _Quest, _Args, Acc) ->
    {ok, Role, Acc};
do_create_task_unit([Prog | Rest], Role = #role{m_drama = MDrama = #m_drama{obj_list = ObjList}}, QuestId, Args, Acc) ->
    case make_task_unit(Prog, Role, QuestId, Args) of
        {ok, DramaObj = #drama_obj{base_id = UnitBaseId}} ->
            NewObjList = lists:keystore(UnitBaseId, #drama_obj.base_id, ObjList, DramaObj),
            NRole = Role#role{m_drama = MDrama#m_drama{obj_list = NewObjList}},
            do_create_task_unit(Rest, NRole, QuestId, Args, [DramaObj | Acc]);
        _False ->
            do_create_task_unit(Rest, Role, QuestId, Args, Acc)
    end;
do_create_task_unit([_ | T], Role, Quest, Args, Plays) ->
    do_create_task_unit(T, Role, Quest, Args, Plays).

%% @doc 生成剧情单位数据
make_task_unit(P = #quest_progress{finish = ?false, param = Param}, Role = #role{m_drama = #m_drama{obj_list = ObjList}}, QuestId, Args) ->
    case quest_data:get(QuestId) of
        QuestData = #quest_data{} ->
            case parse_param(Param, P, QuestData) of
                DramaObjArgs = #drama_quest_unit{base_id = UnitBaseId} ->
                    case lists:keyfind(UnitBaseId, #drama_obj.base_id, ObjList) of
                        false ->
                            make_task_unit(DramaObjArgs, P, Role, QuestData, Args);
                        DramaObj = #drama_obj{} ->
                            ?ERR("[~ts]无法创建单位重复[Obj:~w]", [Role#role.name, DramaObj]),
                            false
                    end;
                _False ->
                    false
            end;
        _False ->
            ?DEBUG("没有要创建的单位QuestId:~w Param:~w", [QuestId, {Param, _False}]),
            false
    end;
make_task_unit(_P, _Role, _Quest, _Args) ->
    false.
make_task_unit(
    #drama_quest_unit{
         label = create_obj,
         base_id = UnitBaseId, pos = {DefMap, DefX, DefY},
         dir = Dir, act_type = ActType, type = Type
    },
    #quest_progress{id = ProgId, dyn_ext_data = _DynExtData}
    , Role
    , #quest_data{id = QuestId}
    , _Args
   ) ->
    case unit_data:get(UnitBaseId) of
        #unit_data{name = UnitName, sex = DefSex, career = DefCareer} ->
            Looks = [],
            Unit = #drama_obj{
                base_id = UnitBaseId, type = Type,
                quest_id = QuestId, quest_prog_id = ProgId,
                name = UnitName, map_bid = DefMap, x = DefX, y = DefY,
                dir = Dir, act_type = ActType, looks = Looks, sex = DefSex,
                career = DefCareer
            },
            {ok, Unit};
        _ ->
            ?ERR("[~ts]无法创建单位:[BaseId:~w]不存在", [Role#role.name, UnitBaseId]),
            false
    end;
make_task_unit(_PlotArgs, _Prog, _Role, _QuestData, _Args) ->
    ?ERR("[~ts]无法创建剧情单位:~w", [_Role#role.name, _PlotArgs]),
    false.

%% @doc 删除指定任务进度中创建的剧情单位
-spec remove_task_unit(#role{}, list()) -> #role{}.
remove_task_unit(Role, Progs) ->
    {ok, NRole, DelList} = do_remove_task_unit(Progs, Role, []),
    case DelList of
        [] -> skip;
        _ ->
            ActType = drama_act:act_to_type(remove_obj),
            Plays = [#drama_play{act_type = ActType, base_id = BaseId} || BaseId <- DelList],
            role:pack_send(Role, 11110, {0, Plays})
    end,
    NRole.

do_remove_task_unit([], Role, DelUnitIds) ->
    {ok, Role, DelUnitIds};
do_remove_task_unit([#quest_progress{param = Param} | T], Role, DelUnitIds) ->
    {ok, NRole, NewDelUnitIds} = do_remove_task_unit(Param, Role, DelUnitIds),
    do_remove_task_unit(T, NRole, NewDelUnitIds);
do_remove_task_unit([{create_obj, BaseId, _MapBid, _X, _Y, _Dir} | T], Role = #role{m_drama = MDrama = #m_drama{obj_list = ObjList}}, DelUnitIds) ->
    NewObjList = lists:keydelete(BaseId, #drama_obj.base_id, ObjList),
    NRole = Role#role{m_drama = MDrama#m_drama{obj_list = NewObjList}},
    do_remove_task_unit(T, NRole, [BaseId | DelUnitIds]);
do_remove_task_unit([_ | T], Role, DelUnitIds) ->
    do_remove_task_unit(T, Role, DelUnitIds).

%% @doc 点击剧情单位
-spec click_obj(ObjBaseId :: pos_integer(), Action :: pos_integer(), #role{}) -> {ok} | {ok, bitstring()} | {ok, #role{}} | {ok, bitstring(), #role{}} | {false, bitstring()}.
click_obj(ObjBaseId, Action, Role = #role{m_drama = #m_drama{obj_list = ObjList}}) ->
    case lists:keyfind(ObjBaseId, #drama_obj.base_id, ObjList) of
        DramaObj = #drama_obj{base_id = BaseId} ->
            click_obj_action(DramaObj, unit_data:get(BaseId), Action, Role);
        _ ->
            {false, ?T("剧情单位不存在")}
    end.

%% @doc 点击剧情单位动作
click_obj_action(Obj, UnitData = #unit_data{data = DataList}, 0, Role) ->
    case lists:keyfind(time, 1, DataList) of
        {_, {Time, MsgCfg}} ->
            Msg = case is_list(MsgCfg) of true -> unicode:characters_to_binary(MsgCfg); _ -> MsgCfg end,
            {ok, Msg, Time};
        _ ->
            click_obj_action(Obj, UnitData, 1, Role)
    end;
click_obj_action(#drama_obj{base_id = BaseId}, _UnitData, _Action, Role = #role{m_drama = #m_drama{obj_list = ObjList}}) ->
    case lists:keyfind(BaseId, #drama_obj.base_id, ObjList) of
        DramaObj = #drama_obj{quest_id = QuestId} when QuestId > 0 ->
            kill(Role, DramaObj);
        _ ->
            {ok, Role}
    end;
click_obj_action(_Obj, _UnitData, _Action, _Role) ->
    {false, ?T("不可操作单位")}.

%% @doc 发起剧情战斗
kill(Role, #drama_obj{base_id = BaseId}) ->
    case combat_lib:start_mon_combat(Role, BaseId) of
        {ok, _Pid} ->
            ?DEBUG("[~ts]发起剧情战斗:~w", [Role#role.name, BaseId]),
            {ok, Role};
        Err ->
            ?ERR("[~ts]发起战斗失败:~w", [Role#role.name, Err]),
            {ok, Role}
    end.

%% @doc 重置任务需求剧情
reset_quest(Role = #role{m_quest = #m_quest{quest = Quests}}) ->
    do_quest(Quests, Role).
do_quest([], Role) -> Role;
do_quest([#quest{id = QuestId, progress = Progs} | T], Role) ->
    {ok, NRole, _AddUnitList} = do_create_task_unit(Progs, Role, QuestId, [], []),
    do_quest(T, NRole).

%% @doc 任务扩展参数单位创建
create_extra_unit([], _QuestData, Role) -> Role;
create_extra_unit([{create_obj, UnitBaseId, MapBid, X, Y, Dir} | Rest], QuestData, Role = #role{m_drama = MDrama = #m_drama{obj_list = ObjList}}) ->
    NewRole =
        case lists:keyfind(UnitBaseId, #drama_obj.base_id, ObjList) of
            false ->
                case unit_data:get(UnitBaseId) of
                    #unit_data{name = UnitName, sex = DefSex, career = DefCareer} ->
                        Unit = #drama_obj{base_id = UnitBaseId,
                                          name = UnitName, map_bid = MapBid, x = X, y = Y,
                                          dir = Dir, sex = DefSex,
                                          career = DefCareer
                                         },
                        NewObjList = lists:keystore(UnitBaseId, #drama_obj.base_id, ObjList, Unit),
                        NRole = Role#role{m_drama = MDrama#m_drama{obj_list = NewObjList}},
                        send_drama_obj_act(NRole, [Unit]),
                        NRole;
                    _ ->
                        ?ERR("[~ts]无法创建单位:[BaseId:~w]不存在", [Role#role.name, UnitBaseId]),
                        Role
                end;
            DramaObj = #drama_obj{} ->
                ?ERR("[~ts]无法创建单位重复[Obj:~w]", [Role#role.name, DramaObj]),
                Role
        end,
    create_extra_unit(Rest, QuestData, NewRole);
create_extra_unit([_H | Rest], QuestData, Role) ->
    create_extra_unit(Rest, QuestData, Role);
create_extra_unit(_, _QuestData, Role) -> Role.

%% @doc 移除任务扩展参数剧情单位
remove_extra_unit(Role, #quest{id = QuestId}) ->
    case quest_data:get(QuestId) of
        Data = #quest_data{extra = Extra} ->
            case remove_extra_unit(Extra, Data, Role, []) of
                {NewRole, DelList = [_ | _]} ->
                    ActType = drama_act:act_to_type(remove_obj),
                    Plays = [#drama_play{act_type = ActType, base_id = BaseId} || BaseId <- DelList],
                    role:pack_send(Role, 11110, {0, Plays}),
                    NewRole;
                {NewRole, _} ->
                    NewRole
            end;
        _ ->
            Role
    end.
remove_extra_unit([], _QuestData, Role, Acc) ->
    {Role, Acc};
remove_extra_unit([{create_obj, UnitBaseId, _MapBid, _X, _Y, _Dir} | Rest], QuestData, Role = #role{m_drama = MDrama = #m_drama{obj_list = ObjList}}, Acc) ->
    NewObjList = lists:keydelete(UnitBaseId, #drama_obj.base_id, ObjList),
    NRole = Role#role{m_drama = MDrama#m_drama{obj_list = NewObjList}},
    remove_extra_unit(Rest, QuestData, NRole, [UnitBaseId | Acc]);
remove_extra_unit([_H | Rest], QuestData, Role, Acc) ->
    remove_extra_unit(Rest, QuestData, Role, Acc);
remove_extra_unit(_Unknow, _QuestData, Role, Acc) ->
    {Role, Acc}.

%% @doc 解析创建剧情单位参数
parse_param([], _P, _QuestData) ->
    false;
parse_param([{create_unit, Id, UnitBaseId, Pos, Dir, ActType} | _Rest], _P, _QuestData) ->
    #drama_quest_unit{
       label = create_unit, id = Id, base_id = UnitBaseId
       , pos = Pos, dir = Dir, act_type = ActType
      };
parse_param([{create_rand_unit, Id, UnitBaseId, Pos, Dir, ActType} | _Rest], _P, _QuestData) ->
    #drama_quest_unit{
        label = create_unit, id = Id, base_id = UnitBaseId
        , pos = Pos, dir = Dir, act_type = ActType, is_rand_pos = ?true
    };
parse_param([{create_obj, UnitBaseId, MapBid, X, Y, Dir} | _Rest], _P, _QuestData) ->
    #drama_quest_unit{
         label = create_obj, base_id = UnitBaseId,
         pos = {MapBid, X, Y}, dir = Dir
    };
parse_param([_H | Rest], P, QuestData) ->
    parse_param(Rest, P, QuestData).
