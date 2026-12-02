-- Store.lua: the saved notes, which one is loaded, the note received from the raid leader, and which personal note loads itself for a boss and spec.
local _, RT = ...

local Store = {}
RT.Store = Store

local NEW_NAME = "New note"
local IMPORTED_NAME = "Imported"
local NEW_TEXT = "EncounterID:0;Name:New note\n"
local ALL_SPECS = "all"

Store.ALL_SPECS = ALL_SPECS

local function List(kind)
    return RT.DB()[kind]
end

function Store.List(kind)
    return List(kind)
end

function Store.Get(kind, id)
    for _, note in ipairs(List(kind)) do
        if note.id == id then return note end
    end
end

function Store.New(kind)
    local db = RT.DB()
    local note = { id = db.nextID, name = NEW_NAME, text = NEW_TEXT }
    db.nextID = db.nextID + 1
    table.insert(List(kind), note)
    RT.Fire("NotesChanged")
    return note
end

function Store.Save(kind, id, name, text)
    local note = Store.Get(kind, id)
    if not note then return end
    note.name, note.text = name, text
    RT.Fire("NotesChanged")
end

function Store.Delete(kind, id)
    local list = List(kind)
    for i, note in ipairs(list) do
        if note.id == id then
            table.remove(list, i)
            break
        end
    end
    if Store.LoadedID(kind) == id then Store.Unload(kind) end
    RT.Fire("NotesChanged")
end

function Store.DeleteAll(kind)
    wipe(List(kind))
    Store.Unload(kind)
end

function Store.Import(kind, text)
    local db = RT.DB()
    local sections = RT.Notes.Sections(text)
    local last
    for i = 1, #sections do
        local section = sections[i]
        if section.text:find("%S") then
            local name = section.fields.Name
            last = { id = db.nextID, name = name or IMPORTED_NAME, text = section.text }
            db.nextID = db.nextID + 1
            table.insert(List(kind), last)
        end
    end
    RT.Fire("NotesChanged")
    return last
end

function Store.LoadedID(kind)
    if kind == "shared" then return RT.DB().loadedShared end
    return RT.Char().loadedPersonal
end

function Store.Load(kind, id)
    if kind == "shared" then
        RT.DB().loadedShared = id
        RT.DB().received = nil
    else
        RT.Char().loadedPersonal = id
    end
    RT.Fire("NotesChanged")
end

function Store.Unload(kind)
    if kind == "shared" then
        RT.DB().loadedShared = nil
        RT.DB().received = nil
    else
        RT.Char().loadedPersonal = nil
    end
    RT.Fire("NotesChanged")
end

function Store.Received()
    return RT.DB().received
end

function Store.Receive(text, sender)
    local db = RT.DB()
    db.received = { text = text, sender = sender, at = time() }
    db.loadedShared = nil
    RT.Fire("NotesChanged")
end

local function AutoLoads()
    local char = RT.Char()
    char.autoLoad = char.autoLoad or {}
    return char.autoLoad
end

function Store.AutoLoad(id)
    return AutoLoads()[id]
end

function Store.SetAutoLoad(id, spec)
    AutoLoads()[id] = spec
    RT.Fire("NotesChanged")
end

function Store.AutoLoadFor(encounterID, specID)
    local any
    for _, note in ipairs(List("personal")) do
        local spec = AutoLoads()[note.id]
        local header = spec and RT.Notes.Parse(note.text).header
        if header and tonumber(header.EncounterID) == encounterID then
            if spec == specID then return note.id end
            if spec == ALL_SPECS then any = any or note.id end
        end
    end
    return any
end

function Store.SharedText()
    local db = RT.DB()
    if db.received then return db.received.text end
    local note = db.loadedShared and Store.Get("shared", db.loadedShared)
    return note and note.text
end

function Store.PersonalText()
    local id = RT.Char().loadedPersonal
    local note = id and Store.Get("personal", id)
    return note and note.text
end
