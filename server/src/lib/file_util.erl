%%----------------------------------------------------
%% @doc File工具包
%% @author cayleung@gmail.com
%% @end
%%----------------------------------------------------
-module(file_util).
-export(
    [
        is_file/1, is_dir/1, get_file_type/1
        ,get_files/2
    ]
).
-include("common.hrl").

-include_lib("kernel/include/file.hrl").

%% @spec get_file_type(FileName) -> Type
%% Type = device | directory | regular | other | undefined
%% @doc 获取文件类型
get_file_type(FileName) ->
    case file:read_file_info(FileName) of
    {ok, #file_info{type=Type}} -> Type;
    _ -> undefined
    end.

%% @spec is_file(FileName) -> bool()
%% @doc 是否为文件
is_file(FileName) -> get_file_type(FileName) == regular.

%% @spec is_dir(FileName) -> bool()
%% @doc 是否为文件夹
is_dir(FileName) -> get_file_type(FileName) == directory.

%% @spec get_files(DirName, Opt) -> Files
%% Opt = [Item]
%% Item = file | dir | recursive | {ext, Is, [Extension]} | {regexp, Is, [Regexp]}
%% Is = bool()
%% Extension = extension()
%% Regexp = regexp()
%% Files = [FileName]
%% FileName = list()
%% @doc 获取文件列
%% <div>file 只返回文件
%% dir 只返回目录
%% recursive 进行递归
%% {ext, Is, [Extension]}   扩展名过滤
%% {regexp, Is, [Regexp]}   正则过滤
%% </div>
get_files(DirName, Opt) ->
    case file:list_dir(DirName) of
    {ok, Files} -> 
        {ExtIs, ExtensionList} =
        case lists:keyfind(ext, 1, Opt) of
        false -> {true, []};
        {_, Tmp, Tmp2} -> {Tmp, Tmp2}
        end,
        {RegexpIs, RegexpList} =
        case lists:keyfind(regexp, 1, Opt) of
        false -> {true, []};
        {_, Tmp3, Tmp4} -> {Tmp3, Tmp4}
        end,
        do_get_files(Files, DirName, []
            ,list_util:find([file,dir], Opt, all)
            ,lists:member(recursive, Opt)
            ,ExtIs, ExtensionList, RegexpIs, RegexpList
        );
    _ -> []
    end.

do_get_files([], _BaseDir, Res, _Type, _, _, _, _, _) -> Res;
do_get_files([DirName|T], BaseDir, Res, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList) ->
    FileName = BaseDir ++ "/" ++ DirName,
    case get_file_type(FileName) of
    regular when Type == all orelse Type == file -> 
        NewRes = do_get_files_filter(FileName, Res, ExtIs, ExtensionList, RegexpIs, RegexpList),
        do_get_files(T, BaseDir, NewRes, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList);
    directory ->
        NewRes =
        if Type == all orelse Type == dir ->
            do_get_files_filter(FileName, Res, ExtIs, ExtensionList, RegexpIs, RegexpList);
        true -> Res
        end,
        case Recursive of
        true ->
            case file:list_dir(FileName) of
            {ok, Files} -> 
                NewRes2 = do_get_files(Files, FileName, NewRes, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList),
                do_get_files(T, BaseDir, NewRes2, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList);
            _ -> do_get_files(T, BaseDir, NewRes, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList)
            end;
        false -> do_get_files(T, BaseDir, NewRes, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList)
        end;
    _ -> do_get_files(T, BaseDir, Res, Type, Recursive, ExtIs, ExtensionList, RegexpIs, RegexpList)
    end.

do_get_files_filter(FileName, Res, ExtIs, ExtensionList, RegexpIs, RegexpList) ->
    case (ExtensionList == [] orelse lists:member(filename:extension(FileName), ExtensionList) == ExtIs)
        andalso (RegexpList == [] orelse regexp(FileName, RegexpList) == RegexpIs)
    of
    false -> Res;
    true -> [FileName|Res]
    end.

%% @hidden
regexp(_Text, []) -> false;
regexp(Text, [H | L]) ->
    case re:run(Text, H, [{capture, none}, caseless, unicode]) of
    match -> true;
    _ -> regexp(Text, L)
    end.
