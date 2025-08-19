%%----------------------------------------------------
%% @doc 头像信息
%% 
%% @author whjing2012
%% @end
%%----------------------------------------------------
-define(FACE_VER, 1).

-define(FACE_STATUS_NO, 0).         %% 没有自定义
-define(FACE_STATUS_UPLOADING, 1).  %% 上传审核中
-define(FACE_STATUS_FINISH, 2).     %% 正常使用

-define(FACE_UPLOAD_SECRETID, <<"AKIDXt0tXwN2bCajdId06wXsx3zgGsHSZ8A0">>).
-define(FACE_UPLOAD_SECRETKEY, <<"lHYbPxvlLp45sQjqxpUv86pIYhbFdniN">>).

-record(m_face, {
    ver = ?FACE_VER
    ,status = ?FACE_STATUS_NO     %% 状态
    ,update_time = 0              %% 上传更新时间
    ,file = <<>>                  %% 文件名
}).
